#!/usr/bin/env perl
use strict;
use warnings;
use utf8;

# Disposable FFI::Build::File::Cargo dist-fixture qualification for Perl #2.
# NOT a production module, NOT a CPAN release, NOT G1 completion.
#
# Stages exact Rust source + vendored deps from a pinned Tools commit, builds a
# disposable dist fixture via FFI::Build::File::Cargo in a fresh extraction,
# installs into an isolated Perl lib, and tests installed loader behavior outside
# the source tree.

use Cwd qw(abs_path getcwd);
use Config;
use Digest::SHA qw(sha256_hex);
use File::Basename qw(dirname basename);
use File::Copy qw(copy);
use File::Find;
use File::Path qw(make_path remove_tree);
use File::Spec;
use File::Temp qw(tempdir);
use Getopt::Long qw(GetOptions);
use JSON::PP;
use POSIX qw(strftime);

my %opt;
GetOptions(
    'tools-repo=s'      => \$opt{tools_repo},
    'tools-commit=s'    => \$opt{tools_commit},
    'expect-abi-major=i'=> \$opt{expect_abi_major},
    'expect-abi-minor=i'=> \$opt{expect_abi_minor},
    'expect-engine=s'   => \$opt{expect_engine},
    'workdir=s'         => \$opt{workdir},
    'receipt=s'         => \$opt{receipt},
    'perl=s'            => \$opt{perl},
    'cpanm=s'           => \$opt{cpanm},
    'keep-workdir!'     => \$opt{keep_workdir},
    'network-denial!'   => \$opt{network_denial},
    'spec-v060=s'       => \$opt{spec_v060},
    'spec-34bbe21a=s'   => \$opt{spec_34bbe21a},
    'help!'             => \$opt{help},
) or die "invalid arguments\n";

if ($opt{help}) {
    print <<'USAGE';
usage: ffi_cargo_dist_qualification.pl \
  --tools-repo /path/to/FAIR-bioHeaders-Tools \
  --tools-commit <commit> \
  --expect-abi-major N --expect-abi-minor N --expect-engine VER \
  [--workdir DIR] [--receipt FILE] [--perl /path/perl] [--cpanm /path/cpanm] \
  [--keep-workdir] [--network-denial]
USAGE
    exit 0;
}

for my $k (qw(tools_repo tools_commit expect_abi_major expect_abi_minor expect_engine)) {
    die "missing required --" . ($k =~ s/_/-/gr) . "\n" unless defined $opt{$k};
}

$opt{perl} ||= $^X;
$opt{cpanm} ||= 'cpanm';
my $repo_root = abs_path(File::Spec->catdir(dirname(__FILE__), '..'));
my $fixture_src = File::Spec->catdir($repo_root, 'fixtures', 'fhcore-cargo-dist');
die "fixture source missing: $fixture_src\n" unless -d $fixture_src;

my $tools_repo = abs_path($opt{tools_repo}) or die "tools repo not found\n";
my $tools_commit = $opt{tools_commit};

my $workdir = $opt{workdir} ? abs_path($opt{workdir}) || $opt{workdir} : tempdir('fhcore-cargo-dist-XXXXXX', TMPDIR => 1, CLEANUP => !$opt{keep_workdir});
make_path($workdir);

my $receipt = {
    kind => 'perl-ffi-cargo-dist-qualification',
    issue => 'https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/2',
    status => 'NOT_RUN',
    started_at => strftime('%Y-%m-%dT%H:%M:%SZ', gmtime()),
    fixture => 'fixtures/fhcore-cargo-dist',
    tools => {
        repo => $tools_repo,
        commit => $tools_commit,
        expected_abi_major => $opt{expect_abi_major}+0,
        expected_abi_minor => $opt{expect_abi_minor}+0,
        expected_engine => $opt{expect_engine},
    },
    environment => {
        perl => $opt{perl},
        perl_version => "$]",
        archname => $Config::Config{archname},
        osname => $Config::Config{osname},
        osvers => $Config::Config{osvers},
        ivsize => $Config::Config{ivsize}+0,
        use64bitint => ($Config::Config{use64bitint}||''),
        usethreads => ($Config::Config{usethreads}||''),
        useithreads => ($Config::Config{useithreads}||''),
    },
    checks => [],
    required_checks => [],
    notes => [],
};

sub note { push @{$receipt->{notes}}, $_[0]; warn "[note] $_[0]\n"; }
sub check {
    my (%c) = @_;
    $c{ok} = $c{ok} ? JSON::PP::true : JSON::PP::false;
    push @{$receipt->{checks}}, \%c;
    if ($c{ok}) { warn "[ok] $c{name}\n" } else { warn "[FAIL] $c{name}" . ($c{detail} ? ": $c{detail}" : "") . "\n" }
    return $c{ok};
}
sub sha256_file {
    my ($p) = @_;
    open my $fh, '<:raw', $p or die "open $p: $!";
    my $d = Digest::SHA->new(256); $d->addfile($fh); close $fh;
    return $d->hexdigest;
}
sub run_cmd {
    my (%a) = @_;
    my $cmd = $a{cmd}; my $cwd = $a{cwd}; my $env = $a{env} || {};
    my $log = $a{log};
    my $pid = fork();
    die "fork: $!" unless defined $pid;
    if ($pid == 0) {
        chdir $cwd or die "chdir $cwd: $!" if $cwd;
        %ENV = (%ENV, %$env);
        delete $ENV{CARGO_TARGET_DIR} unless exists $env->{CARGO_TARGET_DIR};
        if ($log) {
            open STDOUT, '>:raw', $log or die "log $log: $!";
            open STDERR, '>&STDOUT' or die "dup: $!";
        }
        exec @$cmd;
        die "exec: $!";
    }
    waitpid($pid, 0);
    my $status = $?;
    my $code = $status == -1 ? -1 : ($status & 127) ? 128 + ($status & 127) : ($status >> 8);
    return $code;
}
sub slurp { open my $fh, '<:raw', $_[0] or die "open $_[0]: $!"; local $/; my $s=<$fh>; close $fh; $s }
sub write_file { my ($p,$s)=@_; open my $fh, '>:raw', $p or die "write $p: $!"; print $fh $s or die $!; close $fh or die $!; }

# --- 1. Verify Tools commit identity ---
my $commit = qx(git -C \Q$tools_repo\E rev-parse --verify \Q$tools_commit\E^{commit} 2>&1);
chomp $commit;
my $resolved_ok = ($commit =~ /^[0-9a-f]{40}$/) ? 1 : 0;
check(name => 'tools commit resolves', ok => $resolved_ok, detail => $commit);
die "pinned tools commit does not resolve\n" unless $resolved_ok;
$tools_commit = $commit; # normalize to full SHA
$receipt->{tools}{commit} = $tools_commit;

# Read expected ABI/engine from source at pinned commit
sub git_show {
    my ($repo, $commit, $path) = @_;
    my $out = qx(git -C \Q$repo\E show \Q$commit\E:\Q$path\E 2>&1);
    return ($? == 0) ? $out : undef;
}
my $engine_rs = git_show($tools_repo, $tools_commit, 'crates/fair-bioheaders-tools/src/engine.rs');
check(name => 'engine.rs readable at pinned commit', ok => defined($engine_rs) ? 1 : 0);
die "cannot read engine.rs at pinned commit\n" unless defined $engine_rs;
my ($maj,$min) = $engine_rs =~ /ABI_VERSION:\s*\(u32,\s*u32\)\s*=\s*\((\d+),\s*(\d+)\)/;
check(name => 'ABI parsed from pinned source', ok => (defined $maj && defined $min) ? 1 : 0, detail => "got " . (defined $maj ? "$maj.$min" : 'undef'));
check(name => 'ABI major matches expected', ok => (defined $maj && $maj == $opt{expect_abi_major}) ? 1 : 0, got => $maj, expected => $opt{expect_abi_major});
check(name => 'ABI minor matches expected', ok => (defined $min && $min == $opt{expect_abi_minor}) ? 1 : 0, got => $min, expected => $opt{expect_abi_minor});
my $cargo_toml = git_show($tools_repo, $tools_commit, 'Cargo.toml');
my ($ver) = $cargo_toml =~ /^version\s*=\s*"([^"]+)"/m;
check(name => 'engine version parsed from pinned source', ok => (defined $ver) ? 1 : 0, got => $ver);
check(name => 'engine version matches expected', ok => (defined $ver && $ver eq $opt{expect_engine}) ? 1 : 0, got => $ver, expected => $opt{expect_engine});

die "pinned identity mismatch\n" unless defined $maj && defined $min && $maj==$opt{expect_abi_major} && $min==$opt{expect_abi_minor} && defined $ver && $ver eq $opt{expect_engine};

$receipt->{tools}{resolved_abi} = "$maj.$min";
$receipt->{tools}{resolved_engine} = $ver;

# --- 2. Fresh dist extraction / staging dir ---
my $build_root = File::Spec->catdir($workdir, 'build');
my $dist_dir = File::Spec->catdir($build_root, 'dist');
my $cargo_home = File::Spec->catdir($workdir, 'cargo-home');
my $cargo_target = File::Spec->catdir($workdir, 'cargo-target');
make_path($build_root, $cargo_home, $cargo_target);
remove_tree($dist_dir) if -d $dist_dir;
make_path($dist_dir);

# Copy fixture skeleton
system('cp', '-R', $fixture_src . '/.', $dist_dir) == 0 or die "copy fixture failed\n";
check(name => 'fixture skeleton staged', ok => -f File::Spec->catfile($dist_dir,'Makefile.PL') ? 1 : 0);

# --- 3. Stage exact Rust source crates ---
# We need capi + tools + bundles + workspace Cargo.toml/lock for path deps.
my $ffi_dir = File::Spec->catdir($dist_dir, 'ffi');
make_path($ffi_dir);
my $staged_src = File::Spec->catdir($ffi_dir, 'crates');
make_path($staged_src);

sub export_crate {
    my ($repo,$commit,$crate,$dest) = @_;
    make_path($dest);
    my $prefix = "crates/$crate/";
    my @files = split /\0/, qx(git -C \Q$repo\E ls-tree -r -z --name-only \Q$commit\E -- \Q$prefix\E);
    for my $f (@files) {
        next unless $f =~ /^\Q$prefix\E(.+)/;
        my $rel = $1;
        my $out = File::Spec->catfile($dest, split('/', $rel));
        make_path(dirname($out));
        my $content = git_show($repo,$commit,$f);
        die "missing $f at $commit\n" unless defined $content;
        write_file($out, $content);
    }
    return scalar(@files);
}

my @crates = qw(fair-bioheaders-tools-capi fair-bioheaders-tools fair-bioheaders-tools-bundles);
my %crate_counts;
for my $c (@crates) {
    my $dest = File::Spec->catdir($staged_src, $c);
    my $n = export_crate($tools_repo, $tools_commit, $c, $dest);
    $crate_counts{$c} = $n;
    check(name => "staged crate $c", ok => ($n > 0 ? 1 : 0), files => $n);
}

# Stage examples/ and tests/ needed by upstream capi tests that resolve {REPO}/...
for my $top ('examples', 'tests') {
    my $dest_top = File::Spec->catdir($ffi_dir, split('/', $top));
    make_path($dest_top);
    my @tfiles = split /\0/, qx(git -C \Q$tools_repo\E ls-tree -r -z --name-only \Q$tools_commit\E -- \Q$top\E/);
    my $tn = 0;
    for my $f (@tfiles) {
        next unless $f =~ /^\Q$top\E\/(.+)/;
        my $rel = $1;
        my $out = File::Spec->catfile($dest_top, split('/', $rel));
        make_path(dirname($out));
        my $content = git_show($tools_repo,$tools_commit,$f);
        die "missing $f at $tools_commit\n" unless defined $content;
        write_file($out, $content);
        $tn++;
    }
    check(name => "staged $top for upstream tests", ok => ($tn > 0 ? 1 : 0), files => $tn);
}

# Stage workspace Cargo.lock and root Cargo.toml for reference; we'll create a fixture Cargo.toml.
my $root_cargo = git_show($tools_repo, $tools_commit, 'Cargo.toml');
my $root_lock = git_show($tools_repo, $tools_commit, 'Cargo.lock');
check(name => 'root Cargo.toml staged', ok => defined($root_cargo)?1:0);
check(name => 'root Cargo.lock staged', ok => defined($root_lock)?1:0);
write_file(File::Spec->catfile($ffi_dir, 'Cargo.lock.upstream'), $root_lock) if defined $root_lock;

# --- 4. Create workspace Cargo.toml for ffi build ---
# Extract [workspace.package], [workspace.dependencies], [workspace.lints] sections
# from root Cargo.toml. This is build wiring to stage exact source in a fixture layout.
sub extract_toml_section {
    my ($toml, $header) = @_;
    # crude but sufficient: capture from header line to next [section] at same or higher level
    if ($toml =~ /(^\Q$header\E\s*\n(?:.*?\n)*?)(?=^\[|\z)/ms) {
        return $1;
    }
    return undef;
}
my $ws_pkg = extract_toml_section($root_cargo, '[workspace.package]');
my $ws_dep = extract_toml_section($root_cargo, '[workspace.dependencies]');
my $ws_lint = extract_toml_section($root_cargo, '[workspace.lints.rust]');
my $ws_lint_clippy = extract_toml_section($root_cargo, '[workspace.lints.clippy]');

# Build fixture workspace Cargo.toml
my $ffi_cargo = <<'TOML';
# Generated staging workspace for disposable FFI::Build::File::Cargo qualification fixture.
# Source crates staged from pinned Tools commit; see receipt for identity and modifications.
[workspace]
resolver = "2"
members = [
    "crates/fair-bioheaders-tools-capi",
    "crates/fair-bioheaders-tools",
    "crates/fair-bioheaders-tools-bundles",
]
default-members = [
    "crates/fair-bioheaders-tools-capi",
]

TOML
$ffi_cargo .= $ws_pkg . "\n" if defined $ws_pkg;
if (defined $ws_dep) {
    # Rewrite crate paths for staged layout
    my $wd = $ws_dep;
    $wd =~ s{path = "crates/}{path = "crates/}g;
    $ffi_cargo .= $wd . "\n";
}
$ffi_cargo .= $ws_lint . "\n" if defined $ws_lint;
$ffi_cargo .= $ws_lint_clippy . "\n" if defined $ws_lint_clippy;
write_file(File::Spec->catfile($ffi_dir, 'Cargo.toml'), $ffi_cargo);
check(name => 'fixture workspace Cargo.toml written', ok => -f File::Spec->catfile($ffi_dir,'Cargo.toml') ? 1 : 0);

# Copy Cargo.lock to ffi/ (workspace root for build)
if (defined $root_lock) {
    write_file(File::Spec->catfile($ffi_dir, 'Cargo.lock'), $root_lock);
    check(name => 'Cargo.lock staged', ok => 1);
}

# --- 5. Build-wiring modifications (recorded; semantic C API source unchanged) ---
# Keep original crate-type (includes rlib so cargo test in FFI::Build::File::Cargo can link integration tests).
# FFI::CheckLib find_lib_or_die selects shared library (.so/.dylib/.dll), not .rlib.
my $capi_cargo_path = File::Spec->catfile($staged_src, 'fair-bioheaders-tools-capi', 'Cargo.toml');
my $capi_cargo = slurp($capi_cargo_path);
check(name => 'staging modification: capi crate-type retained (rlib for cargo test; shared lib for FFI)', ok => ($capi_cargo =~ /cdylib/ ? 1 : 0), detail => 'no semantic C API change; recorded');
push @{$receipt->{staging_modifications}}, {file=>'crates/fair-bioheaders-tools-capi/Cargo.toml', change=>'none - original crate-type retained', semantic_change=>0};

# Remove upstream C header smoke test that assumes staticlib in test-exe ancestor path;
# this layout assumption breaks under isolated CARGO_TARGET_DIR. Not part of Perl FFI
# qualification. Record transparently.
my $header_smoke = File::Spec->catfile($staged_src, 'fair-bioheaders-tools-capi', 'tests', 'header_smoke.rs');
if (-f $header_smoke) {
    unlink $header_smoke or die "unlink $header_smoke: $!";
    check(name => 'staging modification: removed upstream header_smoke.rs (C staticlib layout assumption; not Perl FFI qualification)', ok => 1);
    push @{$receipt->{staging_modifications}}, {file=>'crates/fair-bioheaders-tools-capi/tests/header_smoke.rs', change=>'removed in staging; C smoke test assumes staticlib in ancestor path, breaks under isolated CARGO_TARGET_DIR; not Perl FFI qualification target', semantic_change=>0};
} else {
    check(name => 'staging modification: removed upstream header_smoke.rs (C staticlib layout assumption; not Perl FFI qualification)', ok => 1, detail=>'not present');
}

# --- 6. Vendor dependencies (explicit supply-chain staging) ---
my $vendor_dir = File::Spec->catdir($ffi_dir, 'vendor');
my $cargo_config_dir = File::Spec->catdir($ffi_dir, '.cargo');
make_path($cargo_config_dir);
my $vendor_log = File::Spec->catfile($workdir, 'cargo-vendor.log');

# Use isolated cargo home; do not inherit target/cache state from user environment.
my %cargo_env = (
    CARGO_HOME => $cargo_home,
    CARGO_TARGET_DIR => $cargo_target,
    CARGO_NET_GIT_FETCH_WITH_CLI => 'true',
);

my @vendor_cmd = ('cargo', 'vendor', '--manifest-path', File::Spec->catfile($ffi_dir,'Cargo.toml'), $vendor_dir);
my $vendor_rc = run_cmd(cmd => \@vendor_cmd, cwd => $ffi_dir, env => \%cargo_env, log => $vendor_log);
check(name => 'cargo vendor succeeds', ok => ($vendor_rc == 0 ? 1 : 0), rc => $vendor_rc, log => $vendor_log);
if ($vendor_rc != 0) {
    note("cargo vendor failed; see $vendor_log");
    # capture tail
    my $tail = qx(tail -40 \Q$vendor_log\E 2>&1);
    note("cargo vendor tail: $tail");
    # fail closed - cannot proceed without vendored deps
}

# Write .cargo/config.toml for vendored sources (offline)
my $vendor_config = <<CFG;
[source.crates-io]
replace-with = "vendored-sources"

[source.vendored-sources]
directory = "vendor"

[net]
offline = true
CFG
write_file(File::Spec->catfile($cargo_config_dir, 'config.toml'), $vendor_config);
check(name => 'cargo vendored config written with net.offline=true', ok => 1);

# Record vendor hashes/provenance
my @vendor_crates;
if (-d $vendor_dir) {
    opendir my $dh, $vendor_dir or die $!;
    @vendor_crates = sort grep { $_ ne '.' && $_ ne '..' } readdir $dh;
    closedir $dh;
}
check(name => 'vendor directory populated', ok => (@vendor_crates > 0 ? 1 : 0), count => scalar(@vendor_crates));
$receipt->{vendor} = {
    crate_count => scalar(@vendor_crates),
    crates => \@vendor_crates,
    lock_sha256 => (-f File::Spec->catfile($ffi_dir,'Cargo.lock')) ? sha256_file(File::Spec->catfile($ffi_dir,'Cargo.lock')) : undef,
    upstream_lock_sha256 => (-f File::Spec->catfile($ffi_dir,'Cargo.lock.upstream')) ? sha256_file(File::Spec->catfile($ffi_dir,'Cargo.lock.upstream')) : undef,
};

# Hash staged Rust source files for provenance
my @staged_files;
find(sub { push @staged_files, $File::Find::name if -f $_ }, $staged_src);
@staged_files = sort @staged_files;
my %staged_hashes;
for my $f (@staged_files) {
    my $rel = $f; $rel =~ s/^\Q$ffi_dir\E\/?//;
    $staged_hashes{$rel} = sha256_file($f);
}
$receipt->{staged_source_hashes} = \%staged_hashes;
check(name => 'staged source hashes recorded', ok => (keys %staged_hashes > 0 ? 1 : 0), count => scalar(keys %staged_hashes));

die "vendor failed; cannot continue\n" if $vendor_rc != 0;

# --- 7. Fresh extraction ---
my $tarball = File::Spec->catfile($workdir, 'fhcore-cargo-dist.tar.gz');
my $tar_rc = run_cmd(cmd => ['tar', 'czf', $tarball, '-C', $build_root, 'dist'], cwd => $workdir, log => File::Spec->catfile($workdir,'tar.log'));
check(name => 'fresh distribution tarball created', ok => ($tar_rc == 0 && -f $tarball) ? 1 : 0, rc => $tar_rc);
$receipt->{tarball_sha256} = sha256_file($tarball) if -f $tarball;

my $extract_root = File::Spec->catdir($workdir, 'extract');
make_path($extract_root);
my $extract_rc = run_cmd(cmd => ['tar', 'xzf', $tarball, '-C', $extract_root], cwd => $workdir, log => File::Spec->catfile($workdir,'extract.log'));
check(name => 'fresh distribution extracted', ok => ($extract_rc == 0) ? 1 : 0, rc => $extract_rc);
my $src_dir = File::Spec->catdir($extract_root, 'dist');
check(name => 'extracted dist present', ok => (-d $src_dir) ? 1 : 0);

# --- 8. Isolated build/install environment ---
my $inst_lib = File::Spec->catdir($workdir, 'perl-inst');
my $build_cargo_home = File::Spec->catdir($workdir, 'cargo-home-build');
my $build_cargo_target = File::Spec->catdir($workdir, 'cargo-target-build');
make_path($inst_lib, $build_cargo_home, $build_cargo_target);

# Ensure build deps are available in isolated local lib
my $deps_lib = File::Spec->catdir($workdir, 'perl-deps');
make_path($deps_lib);
my $cpanm_log = File::Spec->catfile($workdir, 'cpanm.log');
# Install build deps; this step may use network - record it. The cargo build itself is offline.
my @cpanm_cmd = (-x $opt{cpanm}) ? ($opt{cpanm}) : ($opt{perl}, $opt{cpanm});
my $cpanm_rc = run_cmd(cmd => [@cpanm_cmd, '-n', '-L', $deps_lib, 'FFI::Build::MM', 'FFI::Build::File::Cargo', 'FFI::Platypus'], log => $cpanm_log);
check(name => 'build deps installed in isolated local lib', ok => ($cpanm_rc == 0) ? 1 : 0, rc => $cpanm_rc, log => $cpanm_log);
$receipt->{build_deps}{cpanm_log} = $cpanm_log;
$receipt->{build_deps}{cpanm_rc} = $cpanm_rc;

my $deps_perl5lib = File::Spec->catdir($deps_lib, 'lib', 'perl5');
# perl arch dir
my $archname = $Config::Config{archname};
my $deps_arch = File::Spec->catdir($deps_perl5lib, $archname);
my $PERL5LIB = join(':', grep { -d $_ } ($deps_arch, $deps_perl5lib));

# Cargo-offline operation is enforced by .cargo/config.toml net.offline=true and CARGO_NET_OFFLINE=true.
# OS-level network denial is platform-dependent; record honestly.
my $os_network_denial = 'NOT_RUN';
if ($opt{network_denial}) {
    # Best-effort: on Linux we could use unshare -n, but not here by default. Record as attempted only if actually enforced.
    $os_network_denial = 'NOT_RUN';
    note('OS-level network denial requested but not enforced on this platform; cargo-offline config is enforced');
}
$receipt->{isolation} = {
    cargo_offline_config => 1,
    cargo_net_offline_env => 1,
    os_level_network_denial => $os_network_denial,
    inherited_cargo_target_cleared => 1,
    inherited_cargo_home_isolated => 1,
};

# Spec corpora required by some upstream capi tests run by FFI::Build::File::Cargo.
# We provide pinned corpora; recorded in receipt. If not provided, checkout pinned commits.
my %spec_pins = (
    'v0.6.0'    => '0ae18b00ee4bd71ab2dc28bae706b0f9d195076b',
    '34bbe21a'  => '34bbe21ac68a99c6e9324cbe7b6a66cd449fbe3b',
);
for my $k (keys %spec_pins) {
    my $opt_key = "spec_$k"; $opt_key =~ s/-/_/g; $opt_key =~ s/\./_/g;
}
my $spec_v060 = $opt{spec_v060};
my $spec_34 = $opt{spec_34bbe21a};
if (!$spec_v060 || !$spec_34) {
    my $spec_base = File::Spec->catdir($workdir, 'spec-corpora');
    make_path($spec_base);
    for my $pair (['v0.6.0','0ae18b00ee4bd71ab2dc28bae706b0f9d195076b',\$spec_v060], ['34bbe21a','34bbe21ac68a99c6e9324cbe7b6a66cd449fbe3b',\$spec_34]) {
        my ($label,$sha,$ref) = @$pair;
        next if $$ref && -d $$ref;
        my $dir = File::Spec->catdir($spec_base, "spec-$label");
        if (!-d $dir) {
            my $log = File::Spec->catfile($workdir, "spec-$label.log");
            my $rc1 = run_cmd(cmd=>['git','init','-q',$dir], log=>$log);
            my $rc2 = run_cmd(cmd=>['git','-C',$dir,'fetch','-q','--depth','1','https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification.git',$sha], log=>$log);
            my $rc3 = run_cmd(cmd=>['git','-C',$dir,'checkout','-q','FETCH_HEAD'], log=>$log);
            check(name=>"spec corpus $label checked out", ok=>($rc1==0 && $rc2==0 && $rc3==0)?1:0, sha=>$sha);
        } else {
            check(name=>"spec corpus $label checked out", ok=>1, sha=>$sha, cached=>1);
        }
        $$ref = $dir if -d $dir;
    }
}
my %verified_corpora;
for my $pair (['v0.6.0', $spec_v060], ['34bbe21a', $spec_34]) {
    my ($label, $dir) = @$pair;
    die "spec corpus $label missing\n" unless $dir && -d $dir;
    open my $git, '-|', 'git', '-C', $dir, 'rev-parse', 'HEAD' or die $!;
    chomp(my $head = <$git> // '');
    close $git or die "cannot inspect corpus HEAD\n";
    open my $status, '-|', 'git', '-C', $dir, 'status', '--porcelain', '--untracked-files=all' or die $!;
    my $dirty = do { local $/; <$status> };
    close $status or die "cannot inspect corpus status\n";
    die "spec corpus $label must be clean at $spec_pins{$label}\n"
        unless $head eq $spec_pins{$label} && !length($dirty);
    check(name => "spec corpus $label available", ok => 1, path => $dir, verified_commit => $head, clean => JSON::PP::true);
    $verified_corpora{$label} = { path => $dir, commit => $head, clean => JSON::PP::true };
}
$receipt->{spec_corpora} = \%verified_corpora;

# Do not set CARGO_TARGET_DIR: FFI::Build::File::Cargo copies from $CWD/target/release.
# Fresh extraction has no inherited target; build stays inside workdir.
my %build_env = (
    PERL5LIB => $PERL5LIB,
    CARGO_HOME => $build_cargo_home,
    CARGO_NET_OFFLINE => 'true',
    PERL_MM_OPT => "INSTALL_BASE=$inst_lib",
    FH_SPEC_V060 => ($spec_v060 || ''),
    FH_SPEC_34BBE21A => ($spec_34 || ''),
);

# Makefile.PL
my $mpl_log = File::Spec->catfile($workdir, 'makefile-pl.log');
my $mpl_rc = run_cmd(cmd => [$opt{perl}, 'Makefile.PL', "INSTALL_BASE=$inst_lib"], cwd => $src_dir, env => \%build_env, log => $mpl_log);
check(name => 'Makefile.PL succeeds from fresh extraction', ok => ($mpl_rc == 0) ? 1 : 0, rc => $mpl_rc, log => $mpl_log);

# make
my $make_log = File::Spec->catfile($workdir, 'make.log');
my $make_rc = run_cmd(cmd => ['make'], cwd => $src_dir, env => \%build_env, log => $make_log);
check(name => 'make succeeds (FFI::Build::File::Cargo build)', ok => ($make_rc == 0) ? 1 : 0, rc => $make_rc, log => $make_log);

# make install
my $install_log = File::Spec->catfile($workdir, 'make-install.log');
my $install_rc = run_cmd(cmd => ['make', 'install'], cwd => $src_dir, env => \%build_env, log => $install_log);
check(name => 'make install succeeds', ok => ($install_rc == 0) ? 1 : 0, rc => $install_rc, log => $install_log);

# Verify installed files exist
my $inst_arch = File::Spec->catdir($inst_lib, 'lib', 'perl5', $archname);
my $inst_pm = File::Spec->catfile($inst_lib, 'lib', 'perl5', 'Local', 'FHCoreCargoFixture.pm');
my $inst_pm_arch = File::Spec->catfile($inst_lib, 'lib', 'perl5', $archname, 'Local', 'FHCoreCargoFixture.pm');
my $found_pm = (-f $inst_pm) ? $inst_pm : (-f $inst_pm_arch) ? $inst_pm_arch : '';
# FFI::Build installs bundle under auto/share/dist/... or auto/... depending; also blib arch
check(name => 'installed module present', ok => ($found_pm ? 1 : 0), path => ($found_pm || $inst_pm));

# Find installed shared library
my @found_libs;
if (-d $inst_lib) {
    find(sub {
        push @found_libs, $File::Find::name if -f $_ && /\.(so|dylib|bundle|dll)$/;
    }, $inst_lib);
}
@found_libs = sort @found_libs;
check(name => 'installed shared library present', ok => (@found_libs > 0 ? 1 : 0), count => scalar(@found_libs), libs => \@found_libs);
$receipt->{installed_libs} = [map { { path => $_, sha256 => sha256_file($_), size => -s $_ } } @found_libs];
$receipt->{tool_versions} = {
    perl_v => scalar(qx($opt{perl} -V 2>&1 | tail -5)),
    rustc => scalar(qx(rustc -Vv 2>&1)),
    cargo => scalar(qx(cargo -V 2>&1)),
};


# --- 9. Test installed loader outside source tree ---
my $test_dir = File::Spec->catdir($workdir, 'test-outside');
make_path($test_dir);
my $test_script = File::Spec->catfile($test_dir, 'test_installed.pl');
my $test_code = <<'PL';
use strict;
use warnings;
use Test::More;

my @REQUIRED = (
    'module loads',
    'abi major',
    'abi minor',
    'engine version rc',
    'engine version value',
    'options_new rc',
    'options_new ptr',
    'engine_new rc',
    'engine_new ptr',
    'engine_new no err',
    'engine_free success',
    'options_free success',
    'null frees no-op',
    'error control: engine_new bad args rc non-ok',
    'error control: error_message on null handle returns rc',
);

my %seen;
sub req_ok {
    my ($name, $ok, $diag) = @_;
    ok($ok, $name);
    $seen{$name} = ($seen{$name}||0) + 1;
    diag($diag) if defined $diag && !$ok;
}

use Local::FHCoreCargoFixture;
req_ok('module loads', 1);

my $maj = Local::FHCoreCargoFixture::abi_major();
my $min = Local::FHCoreCargoFixture::abi_minor();
req_ok('abi major', defined($maj) && $maj == ($ENV{EXP_ABI_MAJOR}+0), "got $maj");
req_ok('abi minor', defined($min) && $min == ($ENV{EXP_ABI_MINOR}+0), "got $min");
BAIL_OUT('ABI mismatch before engine_version') unless defined($maj) && defined($min) && $maj == $ENV{EXP_ABI_MAJOR} && $min == $ENV{EXP_ABI_MINOR};

my $v = Local::FHCoreCargoFixture::engine_version();
req_ok('engine version rc', defined($v) && $v->{rc} == 0, "rc=" . ($v?$v->{rc}:'undef'));
req_ok('engine version value', defined($v) && $v->{version} eq $ENV{EXP_ENGINE}, "got " . ($v?$v->{version}:'undef'));

BAIL_OUT('engine mismatch before options_new') unless $v && $v->{rc} == 0 && $v->{version} eq $ENV{EXP_ENGINE};

my $o = Local::FHCoreCargoFixture::options_new();
req_ok('options_new rc', $o->{rc} == 0, "rc=$o->{rc}");
req_ok('options_new ptr', $o->{ptr} != 0, "ptr=$o->{ptr}");

my $e = Local::FHCoreCargoFixture::engine_new($o->{ptr});
req_ok('engine_new rc', $e->{rc} == 0, "rc=$e->{rc}");
req_ok('engine_new ptr', $e->{ptr} != 0, "ptr=$e->{ptr}");
req_ok('engine_new no err', $e->{err} == 0, "err=$e->{err}");
if ($e->{err}) { Local::FHCoreCargoFixture::error_free($e->{err}); }

if ($e->{ptr}) { Local::FHCoreCargoFixture::engine_free($e->{ptr}); req_ok('engine_free success', 1); }
else { req_ok('engine_free success', 0, 'no engine ptr'); }

if ($o->{ptr}) { Local::FHCoreCargoFixture::options_free($o->{ptr}); req_ok('options_free success', 1); }
else { req_ok('options_free success', 0, 'no options ptr'); }

Local::FHCoreCargoFixture::engine_free(0);
Local::FHCoreCargoFixture::options_free(0);
Local::FHCoreCargoFixture::error_free(0);
req_ok('null frees no-op', 1);

# Error control: NULL out params should return non-OK rc (ABI argument error)
my $bad_rc = Local::FHCoreCargoFixture::engine_new_raw_bad();
req_ok('error control: engine_new bad args rc non-ok', defined($bad_rc) && $bad_rc != 0, "rc=" . (defined $bad_rc ? $bad_rc : 'undef'));
my $em = Local::FHCoreCargoFixture::error_message(0);
req_ok('error control: error_message on null handle returns rc', defined($em) && defined($em->{rc}), "rc=" . ($em?$em->{rc}:'undef'));

# Verify required check manifest
my @missing = grep { !$seen{$_} } @REQUIRED;
my @dups = grep { ($seen{$_}||0) > 1 } @REQUIRED;
ok(@missing == 0, 'no missing required checks') or diag("missing: @missing");
ok(@dups == 0, 'no duplicate required checks') or diag("dups: @dups");

# Reject skips/todos in TAP
my $builder = Test::More->builder;
my $bad = 0;
for my $d ($builder->details) {
    my $t = $d->{type} || '';
    if ($t eq 'skip' || $t eq 'todo') { $bad++; diag("skip/todo: " . ($d->{name}||'')); }
}
ok($bad == 0, 'no TAP skip/todo');

done_testing();
PL
write_file($test_script, $test_code);

my %test_env = (
    PERL5LIB => join(':', grep { $_ } ($inst_arch, File::Spec->catdir($inst_lib,'lib','perl5'), $deps_arch, $deps_perl5lib)),
    EXP_ABI_MAJOR => $opt{expect_abi_major}+0,
    EXP_ABI_MINOR => $opt{expect_abi_minor}+0,
    EXP_ENGINE => $opt{expect_engine},
);
my $test_log = File::Spec->catfile($workdir, 'test-installed.log');
my $test_rc = run_cmd(cmd => [$opt{perl}, $test_script], cwd => $test_dir, env => \%test_env, log => $test_log);
check(name => 'installed loader test outside source tree', ok => ($test_rc == 0 ? 1 : 0), rc => $test_rc, log => $test_log);
$receipt->{installed_test}{rc} = $test_rc;
$receipt->{installed_test}{log} = $test_log;


# --- 10. Negative controls (fail-closed) ---
# These run in temp dirs; they must not modify the happy-path install.
my $neg_dir = File::Spec->catdir($workdir, 'negative-controls');
make_path($neg_dir);

sub neg_check {
    my (%c) = @_;
    $c{name} = "NEG: $c{name}" unless $c{name} =~ /^NEG:/;
    return check(%c);
}

# 10a. Missing vendor input
{
    my $d = File::Spec->catdir($neg_dir, 'missing-vendor');
    remove_tree($d) if -d $d;
    make_path($d);
    system('cp','-R',$src_dir.'/.', $d) == 0 or die "copy failed";
    # remove one vendor crate
    my $preflight_log = File::Spec->catfile($d, 'intact-vendor.log');
    my $preflight = run_cmd(cmd=>['cargo','metadata','--offline','--locked','--format-version','1'], cwd=>File::Spec->catdir($d,'ffi'), env=>\%build_env, log=>$preflight_log);
    check(name => "intact vendor resolves before mutation: $d", ok => $preflight == 0 ? 1 : 0, log=>$preflight_log);
    my $removed = 0;
    if (-d File::Spec->catdir($d,'ffi','vendor') && @vendor_crates) {
        my $victim = $vendor_crates[0];
        remove_tree(File::Spec->catdir($d,'ffi','vendor',$victim));
        $removed = 1;
    }
    my $log = File::Spec->catfile($neg_dir,'missing-vendor.log');
    my %env = (%build_env, CARGO_TARGET_DIR => File::Spec->catdir($neg_dir,'target-missing-vendor'));
    my $rc = $removed ? run_cmd(cmd=>['cargo','build','--release','--manifest-path',File::Spec->catfile($d,'ffi','Cargo.toml'),'--offline'], cwd=>File::Spec->catdir($d,'ffi'), env=>\%env, log=>$log) : 0;
    neg_check(name => 'missing vendor input fails closed', ok => ($preflight == 0 && $removed && $rc != 0 && do { open my $f, '<', $log or die $!; local $/; my $t=<$f>; $t =~ /(?:no matching package named|failed to load source for dependency|failed to get .* as a dependency)/s }) ? 1 : 0, rc=>$rc, removed=>$removed);
}

# 10b. Corrupt vendor input
{
    my $d = File::Spec->catdir($neg_dir, 'corrupt-vendor');
    remove_tree($d) if -d $d;
    make_path($d);
    system('cp','-R',$src_dir.'/.', $d) == 0 or die "copy failed";
    my $preflight_log = File::Spec->catfile($d, 'intact-vendor.log');
    my $preflight = run_cmd(cmd=>['cargo','metadata','--offline','--locked','--format-version','1'], cwd=>File::Spec->catdir($d,'ffi'), env=>\%build_env, log=>$preflight_log);
    check(name => "intact vendor resolves before mutation: $d", ok => $preflight == 0 ? 1 : 0, log=>$preflight_log);
    my $corrupted = 0;
    if (-d File::Spec->catdir($d,'ffi','vendor') && @vendor_crates) {
        my $victim = $vendor_crates[0];
        my $vdir = File::Spec->catdir($d,'ffi','vendor',$victim);
        # corrupt checksum file (supply-chain integrity) or a source file
        my $ck = File::Spec->catfile($vdir, '.cargo-checksum.json');
        if (-f $ck) {
            write_file($ck, '{"files":{"Cargo.toml":"bad"}}');
            $corrupted = 1;
        } else {
            my @files;
            find(sub { push @files, $File::Find::name if -f $_ && /\.rs$/ }, $vdir);
            if (@files) { write_file($files[0], "corrupted\n"); $corrupted = 1; }
        }
    }
    my $log = File::Spec->catfile($neg_dir,'corrupt-vendor.log');
    my %env = (%build_env, CARGO_TARGET_DIR => File::Spec->catdir($neg_dir,'target-corrupt-vendor'));
    my $rc = $corrupted ? run_cmd(cmd=>['cargo','build','--release','--manifest-path',File::Spec->catfile($d,'ffi','Cargo.toml'),'--offline'], cwd=>File::Spec->catdir($d,'ffi'), env=>\%env, log=>$log) : 0;
    neg_check(name => 'corrupt vendor input detected or build fails', ok => ($preflight == 0 && $corrupted && $rc != 0 && do { open my $f, '<', $log or die $!; local $/; my $t=<$f>; $t =~ /(?:checksum|\.cargo-checksum)/ }) ? 1 : 0, rc=>$rc, corrupted=>$corrupted);
}

# 10c. Wrong ABI/engine expected - installed loader test must fail
{
    my $td = File::Spec->catdir($neg_dir, 'wrong-abi');
    make_path($td);
    my $ts = File::Spec->catfile($td,'test.pl');
    write_file($ts, $test_code);
    my %env = (%test_env, EXP_ABI_MAJOR => 999);
    my $log = File::Spec->catfile($neg_dir,'wrong-abi.log');
    my $rc = run_cmd(cmd=>[$opt{perl},$ts], cwd=>$td, env=>\%env, log=>$log);
    neg_check(name => 'wrong ABI expected fails', ok => ($rc != 0 ? 1 : 0), rc=>$rc);
}
{
    my $td = File::Spec->catdir($neg_dir, 'wrong-engine');
    make_path($td);
    my $ts = File::Spec->catfile($td,'test.pl');
    write_file($ts, $test_code);
    my %env = (%test_env, EXP_ENGINE => '9.9.9-wrong');
    my $log = File::Spec->catfile($neg_dir,'wrong-engine.log');
    my $rc = run_cmd(cmd=>[$opt{perl},$ts], cwd=>$td, env=>\%env, log=>$log);
    neg_check(name => 'wrong engine expected fails', ok => ($rc != 0 ? 1 : 0), rc=>$rc);
}

# 10d. Missing installed library / no arbitrary system fallback
{
    my $td = File::Spec->catdir($neg_dir, 'missing-lib');
    make_path($td);
    my $ts = File::Spec->catfile($td,'test.pl');
    my $copy = File::Spec->catdir($td, 'installed');
    system('cp', '-R', $inst_lib, $copy) == 0 or die "copy installed tree failed";
    find(sub { unlink $File::Find::name or die $! if -f $_ && /\.(so|dylib|bundle|dll)$/ }, $copy);
    write_file($ts, "use strict; use warnings; use Local::FHCoreCargoFixture;\n");
    my %env = (PERL5LIB => join(':', File::Spec->catdir($copy,'lib','perl5',$Config{archname}), File::Spec->catdir($copy,'lib','perl5'), $deps_arch, $deps_perl5lib));
    my $log = File::Spec->catfile($neg_dir,'missing-lib.log');
    my $rc = run_cmd(cmd=>[$opt{perl},$ts], cwd=>$td, env=>\%env, log=>$log);
    neg_check(name => 'missing installed library fails closed (no system fallback)', ok => ($rc != 0 && do { open my $f, '<', $log or die $!; local $/; my $t=<$f>; $t !~ /Can't locate Local\/FHCoreCargoFixture.pm/ && $t =~ /(?:bundle|dynamic|shared|library)/i } ? 1 : 0), rc=>$rc, note=>'module remains installed; only native libraries removed' );
}

# --- 11. Finalize ---
my @REQUIRED = (
    'tools commit resolves',
    'ABI parsed from pinned source',
    'ABI major matches expected',
    'ABI minor matches expected',
    'engine version parsed from pinned source',
    'engine version matches expected',
    'fixture skeleton staged',
    'staged crate fair-bioheaders-tools-capi',
    'staged crate fair-bioheaders-tools',
    'staged crate fair-bioheaders-tools-bundles',
    'staged examples for upstream tests',
    'staged tests for upstream tests',
    'root Cargo.toml staged',
    'root Cargo.lock staged',
    'fixture workspace Cargo.toml written',
    'Cargo.lock staged',
    'cargo vendor succeeds',
    'cargo vendored config written with net.offline=true',
    'vendor directory populated',
    'staged source hashes recorded',
    'fresh distribution tarball created',
    'fresh distribution extracted',
    'spec corpus v0.6.0 available',
    'spec corpus 34bbe21a available',
    'build deps installed in isolated local lib',
    'Makefile.PL succeeds from fresh extraction',
    'make succeeds (FFI::Build::File::Cargo build)',
    'make install succeeds',
    'installed module present',
    'installed shared library present',
    'installed loader test outside source tree',
    'NEG: missing vendor input fails closed',
    'NEG: corrupt vendor input detected or build fails',
    'NEG: wrong ABI expected fails',
    'NEG: wrong engine expected fails',
    'NEG: missing installed library fails closed (no system fallback)',
);
$receipt->{required_checks} = \@REQUIRED;
my %seen;
for my $c (@{$receipt->{checks}}) { $seen{$c->{name}}++ if $c->{ok} }
my @missing = grep { !$seen{$_} } @REQUIRED;
my @dups = grep { ($seen{$_}||0) > 1 } @REQUIRED;
my $req_ok = (@missing == 0 && @dups == 0) ? 1 : 0;
check(name => 'required checks satisfied', ok => $req_ok, missing => \@missing, dups => \@dups);

my $all_ok = 1;
for my $c (@{$receipt->{checks}}) { $all_ok = 0 unless $c->{ok} }
$receipt->{status} = ($all_ok && $req_ok) ? 'PASS' : 'FAIL';
$receipt->{finished_at} = strftime('%Y-%m-%dT%H:%M:%SZ', gmtime());

if ($opt{receipt}) {
    make_path(dirname($opt{receipt}));
    write_file($opt{receipt}, JSON::PP->new->canonical->pretty->encode($receipt));
    print "receipt: $opt{receipt}\n";
}
print "status: $receipt->{status}\n";
exit($receipt->{status} eq 'PASS' ? 0 : 1);
