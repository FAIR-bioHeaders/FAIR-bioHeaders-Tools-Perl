#!/usr/bin/env perl
use strict;
use warnings;
use utf8;

# Bounded Perl #2 installed-distribution qualification.
# NOT a production module, NOT a CPAN release, NOT a support claim.
#
# Builds and installs a disposable Perl distribution that carries one exact
# libfhcore in a private share directory, then exercises the INSTALLED package
# from outside the source checkout: exact-path discovery, FASTA verification,
# missing/corrupt library, wrong ABI/engine refusal, rollback and platform
# identity.
#
# Usage:
#   PERL5LIB=<local-lib>/lib/perl5 perl scripts/ffi_installed_verify_qualification.pl \
#     --lib /abs/path/libfhcore.(dylib|so|dll) \
#     --fixture /abs/path/valid.fhr.fasta \
#     --expect-abi-major 0 --expect-abi-minor 6 --expect-engine 0.6.0 \
#     [--receipt /path/receipt.json] [--keep]

use Config;
use Cwd qw(abs_path getcwd);
use Digest::SHA qw(sha256_hex);
use File::Basename qw(basename);
use File::Path qw(make_path remove_tree);
use File::Spec;
use File::Temp qw(tempdir);
use Getopt::Long qw(GetOptions);
use IO::Socket::INET;
use JSON::PP;
use Test::More;

my $ORIG_PERL5LIB = $ENV{PERL5LIB} // '';
my %opt;
GetOptions(
    'lib=s'              => \$opt{lib},
    'fixture=s'          => \$opt{fixture},
    'gfa-fixture=s'      => \$opt{gfa_fixture},
    'expect-abi-major=i' => \$opt{expect_abi_major},
    'expect-abi-minor=i' => \$opt{expect_abi_minor},
    'expect-engine=s'    => \$opt{expect_engine},
    'receipt=s'          => \$opt{receipt},
    'keep!'              => \$opt{keep},
    'help!'              => \$opt{help},
) or die "invalid arguments\n";

if ($opt{help}) {
    print "usage: $0 --lib PATH --fixture PATH --expect-abi-major N --expect-abi-minor N --expect-engine VER [--receipt FILE] [--keep]\n";
    exit 0;
}

for my $k (qw(lib fixture expect_abi_major expect_abi_minor expect_engine)) {
    die "missing required --" . ($k =~ s/_/-/gr) . "\n" unless defined $opt{$k};
}

my @REQUIRED_CHECKS = (
    'discover intended candidate',
    'distribution installed',
    'distribution 1.0 configure succeeded',
    'distribution 1.0 build succeeded',
    'distribution 1.0 install succeeded',
    'distribution 2.0 configure succeeded',
    'distribution 2.0 build succeeded',
    'distribution 2.0 install succeeded',
    'injected configure failure detected',
    'injected build failure detected',
    'injected install failure detected',
    'interrupted install detected (signal)',
    'upgrade replaced installed module',
    'installed module loads outside checkout',
    'installed ABI/engine identity',
    'installed bundle identity recorded',
    'installed valid FASTA valid',
    'installed valid FASTA checksum matches',
    'installed changed byte invalid',
    'installed changed byte checksum mismatch',
    'installed missing library refused',
    'installed corrupt library refused',
    'installed wrong ABI refused',
    'installed wrong engine refused',
    'rollback version restored',
    'rollback library digest restored',
    'platform identity recorded',
    'non-zero checks executed',
    'required checks satisfied',
);
my @ISOLATION_CHECKS = (
    'network isolation: outside connect succeeds',
    'network isolation: isolated connect denied',
    'network-isolated runtime valid',
);
push @REQUIRED_CHECKS, @ISOLATION_CHECKS if $ENV{FHCORE_REQUIRE_NETWORK_ISOLATION};
my @GFA_CHECKS = (
    'installed GFA plain valid',
    'installed GFA gzip valid',
    'installed NUL transport typed',
    'installed non-UTF8 header invalid',
    'installed foreign container typed',
    'installed repeated calls stable',
    'installed gzip FASTA valid',
    'installed limit outcome typed',
    'installed streaming valid',
    'installed failed stream construction',
    'installed failed stream feed',
    'installed failed stream finish',
    'installed stream error message survives free',
);
push @REQUIRED_CHECKS, @GFA_CHECKS if defined $opt{gfa_fixture};

my $receipt = {
    kind => 'perl-installed-verify-qualification',
    issue => 'https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/2',
    status => 'NOT_RUN',
    environment => {
        perl => "$]",
        archname => $Config{archname},
        osname => $Config{osname},
        osvers => $Config{osvers},
        ivsize => $Config{ivsize} + 0,
        uvsize => $Config{uvsize} + 0,
        use64bitint => ($Config{use64bitint} || ''),
        usethreads => ($Config{usethreads} || ''),
        useithreads => ($Config{useithreads} || ''),
        ccname => ($Config{ccname} || $Config{cc} || ''),
        network_denial => 'OS isolation where available; invalid-proxy control otherwise',
    },
    artifact => {},
    fixture => {},
    checks => [],
    required_checks => [@REQUIRED_CHECKS],
};
my $completed = 0;
my %seen;

sub record_check {
    my (%c) = @_;
    my $name = $c{name} // '';
    if ($name ne '' && $seen{$name}++) {
        $c{ok} = 0;
        $c{error} = "duplicate required check name: $name";
    }
    push @{$receipt->{checks}}, \%c;
    return $c{ok};
}

sub sha256_file {
    my ($path) = @_;
    open my $fh, '<:raw', $path or die "cannot read $path: $!";
    my $sha = Digest::SHA->new(256);
    $sha->addfile($fh);
    close $fh;
    return $sha->hexdigest;
}

sub slurp_raw {
    my ($path) = @_;
    open my $fh, '<:raw', $path or die "cannot read $path: $!";
    local $/;
    my $data = <$fh>;
    close $fh;
    return defined $data ? $data : '';
}

sub write_file {
    my ($path, $content) = @_;
    open my $fh, '>:raw', $path or die "cannot write $path: $!";
    print {$fh} $content or die "cannot write $path: $!";
    close $fh or die "cannot close $path: $!";
}

sub discover_candidate {
    my ($input) = @_;
    return { ok => 0, reason => 'missing path' } unless defined $input && length $input;
    return { ok => 0, reason => 'ambiguous empty path' } if $input =~ /\A\s*\z/;
    unless ($input =~ m{\A/} || $input =~ m{\A[A-Za-z]:[\\/]}) {
        return { ok => 0, reason => 'ambiguous non-path name; system library search refused' }
            unless $input =~ m{[\\/]};
        return { ok => 0, reason => 'absolute path required' };
    }
    my $abs = abs_path($input);
    return { ok => 0, reason => 'path does not resolve' } unless defined $abs;
    return { ok => 0, reason => 'not a regular file' } unless -f $abs;
    return { ok => 0, reason => 'not readable' } unless -r $abs;
    my $base = basename($abs);
    return { ok => 0, reason => 'filename not a recognized fhcore shared library' }
        unless $base =~ /\A(lib)?fhcore\.(dylib|so|dll)(\..+)?\z/ || $base =~ /\Afhcore\.dll\z/;
    return { ok => 1, path => $abs, basename => $base, sha256 => sha256_file($abs), size => -s $abs };
}

# Classify a raw wait status: exit, signal or wait error.
sub classify_wait_status {
    my ($raw, $err) = @_;
    return { kind => 'wait-error', detail => defined $err ? "$err" : 'unknown' } if !defined $raw || $raw == -1;
    my $signal = $raw & 127;
    return { kind => 'signal', signal => $signal, core => ($raw & 128) ? 1 : 0 } if $signal;
    return { kind => 'exit', code => $raw >> 8 };
}

sub _run_child {
    my ($on_started, @cmd) = @_;
    my $pid = open(my $fh, '-|');
    die "fork: $!" unless defined $pid;
    if (!$pid) {
        open STDERR, '>&', \*STDOUT or die "dup: $!";
        exec @cmd;
        exit 127;
    }
    $on_started->($pid) if $on_started;
    local $/;
    my $out = <$fh>;
    close $fh;
    my $st = classify_wait_status($?, $!);
    return ($st, defined $out ? $out : '');
}

sub run_cmd { return _run_child(undef, @_) }

# Start a command, signal it after DELAY seconds, and keep the raw status.
sub run_cmd_interrupted {
    my ($delay, @cmd) = @_;
    return _run_child(sub { my ($pid) = @_; select undef, undef, undef, $delay; kill 'TERM', $pid; }, @cmd);
}

sub status_label {
    my ($s) = @_;
    return "wait-error:$s->{detail}" if $s->{kind} eq 'wait-error';
    return "signal:$s->{signal}" . ($s->{core} ? ':core' : '') if $s->{kind} eq 'signal';
    return "exit:$s->{code}";
}

sub isolation_prefix {
    if ($^O eq 'darwin' && -x '/usr/bin/sandbox-exec') {
        return ['/usr/bin/sandbox-exec', '-p', '(version 1)(allow default)(deny network*)'];
    }
    if ($^O eq 'linux') {
        my ($user_ns) = run_cmd('unshare', '-rn', 'true');
        return ['unshare', '-rn', '--'] if $user_ns->{kind} eq 'exit' && $user_ns->{code} == 0;
        my ($net_ns) = run_cmd('unshare', '-n', 'true');
        return ['unshare', '-n', '--'] if $net_ns->{kind} eq 'exit' && $net_ns->{code} == 0;
    }
    return;
}

my $ISOLATION = $ENV{FHCORE_DISABLE_NETWORK_ISOLATION} ? undef : isolation_prefix();
sub isolate {
    my (@cmd) = @_;
    return @cmd unless $ISOLATION;
    return (@$ISOLATION, @cmd);
}

my $cand = discover_candidate($opt{lib});
ok($cand->{ok}, 'intended candidate discovered by explicit path') or diag(explain($cand));
record_check(name => 'discover intended candidate', ok => $cand->{ok} ? 1 : 0, %$cand);
BAIL_OUT('cannot continue without intended candidate') unless $cand->{ok};

my $fixture_sha = sha256_file($opt{fixture});
my $fixture_bytes = slurp_raw($opt{fixture});
$receipt->{artifact} = {
    path => $cand->{path}, basename => $cand->{basename}, sha256 => $cand->{sha256}, size => $cand->{size},
    expected_abi_major => $opt{expect_abi_major} + 0,
    expected_abi_minor => $opt{expect_abi_minor} + 0,
    expected_engine => $opt{expect_engine},
};
$receipt->{fixture} = { path => $opt{fixture}, sha256 => $fixture_sha, size => length $fixture_bytes };
if (defined $opt{gfa_fixture}) {
    $receipt->{gfa_fixture} = { path => $opt{gfa_fixture}, sha256 => sha256_file($opt{gfa_fixture}), size => -s $opt{gfa_fixture} };
}

my $abi = "$opt{expect_abi_major}.$opt{expect_abi_minor}";
my $tmp = tempdir('perl-installed-verify-XXXXXXXX', DIR => File::Spec->tmpdir, CLEANUP => !$opt{keep});
my $base = File::Spec->catdir($tmp, 'install-base');
my $share = File::Spec->catdir($base, 'lib', 'perl5', 'auto', 'share', 'dist', 'Local-FHCoreInstalled');
my $elsewhere = File::Spec->catdir($tmp, 'elsewhere');
make_path($elsewhere);

my $lib_ext = $cand->{basename} =~ /\.(dylib|so|dll)/ ? $1 : 'so';
my $installed_lib = File::Spec->catfile($share, "libfhcore.$lib_ext");
my $perl_lib = File::Spec->catdir($base, 'lib', 'perl5');

my $MODULE = <<'PM';
package Local::FHCoreInstalled;
use strict;
use warnings;
use FFI::Platypus;

our $VERSION = '__VERSION__';

sub _read_out {
    my ($ffi, $pp, $np) = @_;
    my $p = unpack('Q', $pp);
    my $n = unpack('Q', $np);
    return undef if !$p;
    return '' if $n == 0;
    my $tmp = $ffi->cast('opaque' => 'string', $p);
    return substr($tmp, 0, $n);
}

sub _take_error {
    my ($ffi, $err) = @_;
    return { error_code => 0, error_message => '' } unless $err;
    my $code = fh_error_code($err);
    my ($pp, $np) = (pack('Q', 0), pack('Q', 0));
    fh_error_message($err, unpack('Q', pack('P', $pp)), unpack('Q', pack('P', $np)));
    my $message = _read_out($ffi, $pp, $np);
    fh_error_free($err);
    return { error_code => $code, error_message => $message };
}

sub new {
    my ($class, %arg) = @_;
    my $lib = $arg{lib} // '__LIB__';
    my $expect_abi = $arg{expect_abi} // '__ABI__';
    my $expect_engine = $arg{expect_engine} // '__ENGINE__';
    die "missing library: $lib\n" unless -f $lib && -r $lib;

    my $ffi = FFI::Platypus->new(api => 2);
    $ffi->lib($lib);
    $ffi->attach(fh_abi_major => [] => 'uint32');
    $ffi->attach(fh_abi_minor => [] => 'uint32');
    $ffi->attach(fh_engine_version => ['opaque', 'opaque'] => 'sint32');
    $ffi->attach(fh_engine_new => ['opaque', 'opaque', 'opaque'] => 'sint32');
    $ffi->attach(fh_engine_free => ['opaque'] => 'void');
    $ffi->attach(fh_error_free => ['opaque'] => 'void');
    $ffi->attach(fh_options_new => ['opaque'] => 'sint32');
    $ffi->attach(fh_options_free => ['opaque'] => 'void');
    $ffi->attach(fh_options_set_limit => ['opaque', 'sint32', 'uint64'] => 'sint32');
    $ffi->attach(fh_verify_bytes => ['opaque', 'sint32', 'sint32', 'opaque', 'size_t', 'opaque', 'opaque'] => 'sint32');
    $ffi->attach(fh_result_free => ['opaque'] => 'void');
    $ffi->attach(fh_result_outcome => ['opaque'] => 'sint32');
    $ffi->attach(fh_result_checksum_matches => ['opaque', 'opaque'] => 'sint32');
    $ffi->attach(fh_result_provenance => ['opaque', 'sint32', 'opaque', 'opaque'] => 'sint32');
    $ffi->attach(fh_stream_new => ['opaque', 'sint32', 'sint32', 'opaque', 'opaque'] => 'sint32');
    $ffi->attach(fh_stream_feed => ['opaque', 'opaque', 'size_t', 'opaque', 'opaque'] => 'sint32');
    $ffi->attach(fh_stream_finish => ['opaque', 'opaque', 'opaque'] => 'sint32');
    $ffi->attach(fh_stream_free => ['opaque'] => 'void');
    $ffi->attach(fh_error_code => ['opaque'] => 'sint32');
    $ffi->attach(fh_error_message => ['opaque', 'opaque', 'opaque'] => 'sint32');

    my $got_abi = fh_abi_major() . '.' . fh_abi_minor();
    die "ABI mismatch: expected $expect_abi, got $got_abi\n" if $got_abi ne $expect_abi;

    my $vp = pack('Q', 0); my $vn = pack('Q', 0);
    my $vrc = fh_engine_version(unpack('Q', pack('P', $vp)), unpack('Q', pack('P', $vn)));
    my $engine = $vrc == 0 ? _read_out($ffi, $vp, $vn) : undef;
    die "engine mismatch: expected $expect_engine, got " . ($engine // 'undef') . "\n"
        if !defined $engine || $engine ne $expect_engine;

    my $op = pack('Q', 0);
    my $orc = fh_options_new(unpack('Q', pack('P', $op)));
    my $opts = unpack('Q', $op);
    my $ep = pack('Q', 0); my $errp = pack('Q', 0);
    my $erc = fh_engine_new($opts, unpack('Q', pack('P', $ep)), unpack('Q', pack('P', $errp)));
    my $engine_h = unpack('Q', $ep);
    my $err = unpack('Q', $errp);
    fh_error_free($err) if $err;
    fh_options_free($opts) if $opts;
    die "engine creation failed: rc=$erc\n" if $erc != 0 || !$engine_h;

    return bless { ffi => $ffi, lib => $lib, abi => $got_abi, engine_version => $engine, engine => $engine_h }, $class;
}

sub identity {
    my ($self) = @_;
    return { lib => $self->{lib}, abi => $self->{abi}, engine => $self->{engine_version}, version => $VERSION };
}

sub verify {
    my ($self, $bytes, %arg) = @_;
    return $self->_verify_with($self->{engine}, $bytes, $arg{container} // 0);
}

sub verify_limit {
    my ($self, $bytes, $limit) = @_;
    my $op = pack('Q', 0);
    fh_options_new(unpack('Q', pack('P', $op)));
    my $opts = unpack('Q', $op);
    fh_options_set_limit($opts, 0, $limit);
    my $ep = pack('Q', 0); my $errp = pack('Q', 0);
    fh_engine_new($opts, unpack('Q', pack('P', $ep)), unpack('Q', pack('P', $errp)));
    my $engine = unpack('Q', $ep);
    my $err = unpack('Q', $errp);
    fh_error_free($err) if $err;
    fh_options_free($opts) if $opts;
    die "limit engine creation failed\n" unless $engine;
    my $res = $self->_verify_with($engine, $bytes, 0);
    fh_engine_free($engine);
    return $res;
}

sub _verify_with {
    my ($self, $engine, $bytes, $container) = @_;
    my $ffi = $self->{ffi};
    my $rp = pack('Q', 0); my $errp = pack('Q', 0);
    my $rc = fh_verify_bytes($engine, 1, $container, unpack('Q', pack('P', $bytes)), length($bytes),
        unpack('Q', pack('P', $rp)), unpack('Q', pack('P', $errp)));
    my $err = unpack('Q', $errp);
    if ($rc != 0) {
        fh_error_free($err) if $err;
        die "verify call failed: rc=$rc\n";
    }
    my $res = unpack('Q', $rp);
    die "verify returned no result\n" unless $res;
    my $outcome = fh_result_outcome($res);
    my $trib = pack('i', 0);
    fh_result_checksum_matches($res, unpack('Q', pack('P', $trib)));
    my $tri = unpack('i', $trib);
    my ($bp, $bn) = (pack('Q', 0), pack('Q', 0));
    my $brc = fh_result_provenance($res, 2, unpack('Q', pack('P', $bp)), unpack('Q', pack('P', $bn)));
    my $bundle = $brc == 0 ? _read_out($ffi, $bp, $bn) : undef;
    fh_result_free($res);
    return { outcome => $outcome, checksum_matches => $tri, bundle => $bundle };
}

sub verify_stream {
    my ($self, $bytes, %arg) = @_;
    my $container = $arg{container} // 0;
    my $chunk_size = $arg{chunk_size} // 97;
    my $errp = pack('Q', 0);
    my $sp = pack('Q', 0);
    my $rc = fh_stream_new($self->{engine}, 1, $container, unpack('Q', pack('P', $sp)), unpack('Q', pack('P', $errp)));
    my $err = unpack('Q', $errp);
    if ($rc != 0 || $err) {
        return { stage => 'new', %{ _take_error($self->{ffi}, $err) } };
    }
    my $stream = unpack('Q', $sp);
    for (my $off = 0; $off < length $bytes; $off += $chunk_size) {
        my $chunk = substr($bytes, $off, $chunk_size);
        my $complete = pack('i', 0);
        my $frc = fh_stream_feed($stream, unpack('Q', pack('P', $chunk)), length $chunk,
            unpack('Q', pack('P', $complete)), unpack('Q', pack('P', $errp)));
        $err = unpack('Q', $errp);
        if ($frc != 0 || $err) {
            my $e = _take_error($self->{ffi}, $err);
            fh_stream_free($stream);
            return { stage => 'feed', %$e };
        }
    }
    my $rp = pack('Q', 0);
    $rc = fh_stream_finish($stream, unpack('Q', pack('P', $rp)), unpack('Q', pack('P', $errp)));
    $err = unpack('Q', $errp);
    my $res = unpack('Q', $rp);
    if ($rc != 0 || $err) {
        my $e = _take_error($self->{ffi}, $err);
        fh_result_free($res) if $res;
        fh_stream_free($stream);
        return { stage => 'finish', %$e };
    }
    my $outcome = fh_result_outcome($res);
    my $trib = pack('i', 0);
    my $trc = fh_result_checksum_matches($res, unpack('Q', pack('P', $trib)));
    my $tri = unpack('i', $trib);
    fh_result_free($res);
    fh_stream_free($stream);
    return { stage => 'ok', outcome => $outcome, checksum_matches => $tri, checksum_rc => $trc };
}

# Safe forced failures: the C ABI validates the NULL stream handle.
sub forced_failure {
    my ($self, $stage) = @_;
    my $errp = pack('Q', 0);
    my $rc;
    if ($stage eq 'feed') {
        my $complete = pack('i', 0);
        $rc = fh_stream_feed(0, unpack('Q', pack('P', 'x')), 1,
            unpack('Q', pack('P', $complete)), unpack('Q', pack('P', $errp)));
    }
    elsif ($stage eq 'finish') {
        my $rp = pack('Q', 0);
        $rc = fh_stream_finish(0, unpack('Q', pack('P', $rp)), unpack('Q', pack('P', $errp)));
    }
    else {
        return { stage => $stage, rc => -1, error_code => -1, error_message => 'unknown stage' };
    }
    my $err = unpack('Q', $errp);
    my $e = _take_error($self->{ffi}, $err);
    return { stage => $stage, rc => $rc, %$e };
}

sub DESTROY {
    my ($self) = @_;
    return if !$self->{engine} || ${^GLOBAL_PHASE} eq 'DESTRUCT';
    fh_engine_free($self->{engine});
    $self->{engine} = 0;
}

1;
PM

my $MAKEFILE_PL = <<'MPL';
use strict;
use warnings;
use ExtUtils::MakeMaker;
WriteMakefile(
    NAME         => 'Local::FHCoreInstalled',
    VERSION_FROM => 'lib/Local/FHCoreInstalled.pm',
    PREREQ_PM    => { 'FFI::Platypus' => '2.00' },
    PM           => {
        'lib/Local/FHCoreInstalled.pm' => '$(INST_LIB)/Local/FHCoreInstalled.pm',
        'vendor/__NATIVE__' => '$(INST_LIB)/auto/share/dist/Local-FHCoreInstalled/__NATIVE__',
    },
);
MPL

my $INSTALLED_TEST = <<'IT';
use strict;
use warnings;
use JSON::PP;
use IO::Compress::Gzip qw(gzip);
use Local::FHCoreInstalled;

my %arg;
for my $pair (@ARGV) { my ($k, $v) = split /=/, $pair, 2; $arg{$k} = $v; }
my $mode = $arg{mode} // 'valid';
my $fixture = $arg{fixture} // die "fixture required\n";

my %out;
eval {
    my %new;
    $new{lib} = $arg{lib} if defined $arg{lib};
    $new{expect_abi} = $arg{expect_abi} if defined $arg{expect_abi};
    $new{expect_engine} = $arg{expect_engine} if defined $arg{expect_engine};
    my $m = Local::FHCoreInstalled->new(%new);
    $out{identity} = $m->identity;
    if ($mode eq 'valid' || $mode eq 'tampered') {
        open my $fh, '<:raw', $fixture or die "read $fixture: $!";
        local $/; my $bytes = <$fh>; close $fh;
        if ($mode eq 'tampered') {
            my $gt = index($bytes, "\n>");
            my $nl = index($bytes, "\n", $gt + 1);
            substr($bytes, $nl + 1, 1) = substr($bytes, $nl + 1, 1) eq 'A' ? 'C' : 'A';
        }
        $out{verify} = $m->verify($bytes);
    }
    elsif ($mode eq 'gfa' || $mode eq 'gfa_gzip') {
        open my $gfh, '<:raw', $arg{gfa} or die "read $arg{gfa}: $!";
        local $/; my $gfa = <$gfh>; close $gfh;
        if ($mode eq 'gfa_gzip') {
            my $gz = '';
            gzip(\$gfa => \$gz) or die "gzip failed\n";
            $gfa = $gz;
        }
        $out{verify} = $m->verify($gfa);
    }
    elsif ($mode eq 'nul' || $mode eq 'nonutf8') {
        open my $fh, '<:raw', $fixture or die "read $fixture: $!";
        local $/; my $bytes = <$fh>; close $fh;
        if ($mode eq 'nul') { $bytes =~ s/(\n[ACGTN]+)/$1\0/ or die "no sequence line\n"; }
        else { $bytes =~ s/(;~genome: )/$1\xff/ or die "no genome line\n"; }
        $out{verify} = $m->verify($bytes);
    }
    elsif ($mode eq 'foreign') {
        open my $fh, '<:raw', $fixture or die "read $fixture: $!";
        local $/; my $bytes = <$fh>; close $fh;
        $out{verify} = $m->verify($bytes, container => 6);
    }
    elsif ($mode eq 'fasta_gzip') {
        open my $fh, '<:raw', $fixture or die "read $fixture: $!";
        local $/; my $bytes = <$fh>; close $fh;
        my $gz = '';
        gzip(\$bytes => \$gz) or die "gzip failed\n";
        $out{verify} = $m->verify($gz);
    }
    elsif ($mode eq 'limit') {
        open my $fh, '<:raw', $fixture or die "read $fixture: $!";
        local $/; my $bytes = <$fh>; close $fh;
        $out{verify} = $m->verify_limit($bytes, 8);
    }
    elsif ($mode eq 'stream' || $mode eq 'stream_new_fail') {
        open my $fh, '<:raw', $fixture or die "read $fixture: $!";
        local $/; my $bytes = <$fh>; close $fh;
        $out{stream} = $mode eq 'stream' ? $m->verify_stream($bytes)
                                        : $m->verify_stream($bytes, container => 999);
    }
    elsif ($mode eq 'stream_feed_fail' || $mode eq 'stream_finish_fail') {
        $out{stream} = $m->forced_failure($mode eq 'stream_feed_fail' ? 'feed' : 'finish');
    }
    elsif ($mode eq 'repeat') {
        open my $fh, '<:raw', $fixture or die "read $fixture: $!";
        local $/; my $bytes = <$fh>; close $fh;
        $out{repeat} = [ map { $m->verify($bytes) } 1 .. 3 ];
    }
    1;
} or do { $out{error} = "$@" };
print JSON::PP->new->canonical->encode(\%out);
exit(defined $out{error} ? 1 : 0);
IT

sub install_version {
    my ($version) = @_;
    # A clean build environment per version: no Makefile, blib or object
    # files from a preceding install can satisfy a later step.
    my $vdist = File::Spec->catdir($tmp, "dist-$version");
    my $vmodule_dir = File::Spec->catdir($vdist, 'lib', 'Local');
    make_path($vmodule_dir);
    my $module = $MODULE;
    $module =~ s/__VERSION__/$version/g;
    $module =~ s/__LIB__/$installed_lib/g;
    $module =~ s/__ABI__/$abi/g;
    $module =~ s/__ENGINE__/$opt{expect_engine}/g;
    write_file(File::Spec->catfile($vmodule_dir, 'FHCoreInstalled.pm'), $module);
    my $native = "libfhcore.$lib_ext";
    make_path(File::Spec->catdir($vdist, 'vendor'));
    write_file(File::Spec->catfile($vdist, 'vendor', $native), slurp_raw($cand->{path}));
    my $configure = $MAKEFILE_PL;
    $configure =~ s/__NATIVE__/$native/g;
    write_file(File::Spec->catfile($vdist, 'Makefile.PL'), $configure);
    # Require a new copy from make install, never the preceding install's file.
    unlink($installed_lib) or die "unlink $installed_lib: $!" if -e $installed_lib;
    my $cwd = getcwd();
    chdir $vdist or die "chdir $vdist: $!";
    # Offline control: an unusable proxy and Cargo offline mean any attempted
    # network access during configure/build/install would fail. OS-level
    # network denial is NOT_RUN and is not claimed.
    my %offline = (
        http_proxy => 'http://127.0.0.1:9', https_proxy => 'http://127.0.0.1:9',
        HTTP_PROXY => 'http://127.0.0.1:9', HTTPS_PROXY => 'http://127.0.0.1:9',
        no_proxy => '', NO_PROXY => '', CARGO_NET_OFFLINE => 'true',
    );
    {
        local @ENV{ keys %offline } = values %offline;
        for my $step (['configure', $^X, 'Makefile.PL', "INSTALL_BASE=$base"],
                      ['build', 'make'], ['install', 'make', 'install']) {
            my ($name, @cmd) = @$step;
            my ($st, $out) = run_cmd(isolate(@cmd));
            die "distribution $version $name failed (" . status_label($st) . "): $out\n"
                unless $st->{kind} eq 'exit' && $st->{code} == 0;
            record_check(name => "distribution $version $name succeeded", ok => 1,
                status => status_label($st), offline_control => 'invalid-proxy');
        }
    }
    chdir $cwd or die "chdir $cwd: $!";
    die "distribution $version did not install the expected library at $installed_lib\n"
        unless -f $installed_lib && sha256_file($installed_lib) eq $cand->{sha256};
}

# Injected failures: configure or build failing must be detected, never pass.
sub expect_install_failure {
    my ($label, $makefile, $module) = @_;
    my $dir = File::Spec->catdir($tmp, "control-$label");
    my $control_base = File::Spec->catdir($tmp, "control-base-$label");
    make_path(File::Spec->catdir($dir, 'lib', 'Local'), $control_base);
    write_file(File::Spec->catfile($dir, 'lib', 'Local', 'FHCoreInstalled.pm'), $module);
    write_file(File::Spec->catfile($dir, 'Makefile.PL'), $makefile);
    my $cwd = getcwd();
    chdir $dir or die "chdir $dir: $!";
    my ($cfg_st) = run_cmd($^X, 'Makefile.PL', "INSTALL_BASE=$control_base");
    my $detected;
    if (!($cfg_st->{kind} eq 'exit' && $cfg_st->{code} == 0)) {
        $detected = 1;
    }
    else {
        my ($mk_st) = run_cmd('make');
        if (!($mk_st->{kind} eq 'exit' && $mk_st->{code} == 0)) {
            $detected = 1;
        }
        else {
            my ($ins_st) = run_cmd('make', 'install');
            $detected = !($ins_st->{kind} eq 'exit' && $ins_st->{code} == 0);
        }
    }
    chdir $cwd or die "chdir $cwd: $!";
    ok($detected, "injected $label failure is detected");
    record_check(name => "injected $label failure detected", ok => $detected ? 1 : 0);
}

sub run_installed {
    my (%arg) = @_;
    my @args = map { "$_=$arg{$_}" } grep { defined $arg{$_} } sort keys %arg;
    my $cwd = getcwd();
    chdir $elsewhere or die "chdir $elsewhere: $!";
    local $ENV{PERL5LIB} = join($Config{path_sep} || ':', $perl_lib, grep { length } $ORIG_PERL5LIB);
    my @cmd = $arg{isolate} ? isolate($^X, '-e', $INSTALLED_TEST, @args) : ($^X, '-e', $INSTALLED_TEST, @args);
    my ($st, $out) = run_cmd(@cmd);
    chdir $cwd or die "chdir $cwd: $!";
    # FFI::Platypus may warn before the JSON; take the final JSON object.
    my ($json) = $out =~ /(\{.*\})\s*\z/s;
    my $parsed = $json ? (eval { JSON::PP->new->decode($json) } || {}) : {};
    return ($st, $out, $parsed);
}

if (!$ISOLATION) {
    note('network isolation unavailable on this host; no isolation checks recorded (NOT_RUN)');
}
else {
    subtest 'network isolation control' => sub {
    my $server = IO::Socket::INET->new(LocalAddr => '127.0.0.1', LocalPort => 0, Listen => 1, ReuseAddr => 1)
        or die "cannot listen: $!";
    my $port = $server->sockport;
    my $outside = IO::Socket::INET->new(PeerAddr => '127.0.0.1', PeerPort => $port, Timeout => 2) ? 1 : 0;
    my ($st) = run_cmd(isolate($^X, '-MIO::Socket::INET', '-e',
        'exit(IO::Socket::INET->new(PeerAddr => q(127.0.0.1), PeerPort => $ARGV[0], Timeout => 2) ? 0 : 1)', $port));
    my $inside = ($st->{kind} eq 'exit' && $st->{code} == 0) ? 1 : 0;
    close $server;
    is($outside, 1, 'outside connect succeeds (control is meaningful)');
    is($inside, 0, 'isolated connect is denied');
    record_check(name => 'network isolation: outside connect succeeds', ok => $outside ? 1 : 0);
    record_check(name => 'network isolation: isolated connect denied', ok => !$inside ? 1 : 0);
    };
}

install_version('1.0');
pass('disposable distribution installed expected native library');
record_check(name => 'distribution installed', ok => 1, library_sha256 => $cand->{sha256});

my $control_module = "package Local::FHCoreInstalled;\nour \$VERSION = '9.9';\n1;\n";
expect_install_failure('configure', "die \"injected configure failure\\n\";\n", $control_module);
expect_install_failure('build', <<'CTRL', $control_module);
use strict;
use warnings;
use ExtUtils::MakeMaker;
WriteMakefile(NAME => 'Local::FHCoreInstalled', VERSION_FROM => 'lib/Local/FHCoreInstalled.pm');
sub MY::postamble { "all :: injected_fail\ninjected_fail :\n\t\$(NOECHO) false\n" }
CTRL
expect_install_failure('install', <<'CTRL', $control_module);
use strict;
use warnings;
use ExtUtils::MakeMaker;
WriteMakefile(NAME => 'Local::FHCoreInstalled', VERSION_FROM => 'lib/Local/FHCoreInstalled.pm');
sub MY::postamble { "install :: injected_fail\ninjected_fail :\n\t\$(NOECHO) false\n" }
CTRL

# A real interruption: the install process is signalled while it is running.
{
    my $dir = File::Spec->catdir($tmp, 'control-interrupted');
    my $cbase = File::Spec->catdir($tmp, 'control-base-interrupted');
    make_path(File::Spec->catdir($dir, 'lib', 'Local'), $cbase);
    write_file(File::Spec->catfile($dir, 'lib', 'Local', 'FHCoreInstalled.pm'), $control_module);
    write_file(File::Spec->catfile($dir, 'Makefile.PL'), <<'CTRL');
use strict;
use warnings;
use ExtUtils::MakeMaker;
WriteMakefile(NAME => 'Local::FHCoreInstalled', VERSION_FROM => 'lib/Local/FHCoreInstalled.pm');
sub MY::postamble {
    "install :: slow_interrupt\nslow_interrupt :\n\t\$(NOECHO) \$(MKPATH) \$(DESTINSTALLARCHLIB)/Local\n\t\$(NOECHO) \$(CP) lib/Local/FHCoreInstalled.pm \$(DESTINSTALLARCHLIB)/Local/FHCoreInstalled.pm\n\t\$(NOECHO) sleep 10\n"
}
CTRL
    my $cwd = getcwd();
    chdir $dir or die "chdir $dir: $!";
    my ($cfg) = run_cmd($^X, 'Makefile.PL', "INSTALL_BASE=$cbase");
    die "interrupted control configure failed\n" unless $cfg->{kind} eq 'exit' && $cfg->{code} == 0;
    my ($mk) = run_cmd('make');
    die "interrupted control build failed\n" unless $mk->{kind} eq 'exit' && $mk->{code} == 0;
    my ($ins, $iout) = run_cmd_interrupted(0.5, 'make', 'install');
    chdir $cwd or die "chdir $cwd: $!";
    my $interrupted = $ins->{kind} eq 'signal' && $ins->{signal} == 15;
    ok($interrupted, 'interrupted install is classified as a signal, not success');
    record_check(name => 'interrupted install detected (signal)', ok => $interrupted ? 1 : 0,
        status => status_label($ins));
}

# Snapshot the v1 install for rollback.
my $snapshot = File::Spec->catfile($tmp, 'v1-snapshot.tar');
my $cwd = getcwd();
chdir $base or die "chdir $base: $!";
my ($tar_st, $tar_out) = run_cmd('tar', '-cf', $snapshot, '.');
chdir $cwd or die "chdir $cwd: $!";
ok($tar_st->{kind} eq 'exit' && $tar_st->{code} == 0, 'v1 snapshot created') or diag($tar_out);

my ($irst, $irout, $ir) = run_installed(mode => 'valid', fixture => $opt{fixture}, isolate => 1);
my $irok = $ISOLATION && $irst->{kind} eq 'exit' && $irst->{code} == 0 && ($ir->{verify}{outcome} // -1) == 0;
if ($ISOLATION) {
    ok($irok, 'installed runtime works under network isolation');
    record_check(name => 'network-isolated runtime valid', ok => $irok ? 1 : 0);
}

my ($vst, $vout, $v) = run_installed(mode => 'valid', fixture => $opt{fixture});
ok($vst->{kind} eq 'exit' && $vst->{code} == 0, 'installed test runs outside checkout') or diag($vout);
record_check(name => 'installed module loads outside checkout', ok => ($vst->{kind} eq 'exit' && $vst->{code} == 0) ? 1 : 0, status => status_label($vst));
my $ident = $v->{identity} || {};
ok(($ident->{abi} // '') eq $abi && ($ident->{engine} // '') eq $opt{expect_engine}, 'installed ABI/engine identity');
record_check(name => 'installed ABI/engine identity', ok => (($ident->{abi} // '') eq $abi && ($ident->{engine} // '') eq $opt{expect_engine}) ? 1 : 0, %$ident);
my $bundle = $v->{verify}{bundle} // '';
$receipt->{bundle_id} = $bundle;
ok(length $bundle, 'installed bundle identity recorded');
record_check(name => 'installed bundle identity recorded', ok => length $bundle ? 1 : 0, bundle => $bundle);
ok(($v->{verify}{outcome} // -1) == 0, 'installed valid FASTA outcome valid');
record_check(name => 'installed valid FASTA valid', ok => ($v->{verify}{outcome} // -1) == 0 ? 1 : 0, outcome => $v->{verify}{outcome});
ok(($v->{verify}{checksum_matches} // -1) == 1, 'installed valid FASTA checksum matches');
record_check(name => 'installed valid FASTA checksum matches', ok => ($v->{verify}{checksum_matches} // -1) == 1 ? 1 : 0);

my ($tst, $tout, $tv) = run_installed(mode => 'tampered', fixture => $opt{fixture});
ok(($tv->{verify}{outcome} // -1) == 1, 'installed changed byte invalid');
record_check(name => 'installed changed byte invalid', ok => ($tv->{verify}{outcome} // -1) == 1 ? 1 : 0, outcome => $tv->{verify}{outcome});
ok(($tv->{verify}{checksum_matches} // -1) == 0, 'installed changed byte checksum mismatch');
record_check(name => 'installed changed byte checksum mismatch', ok => ($tv->{verify}{checksum_matches} // -1) == 0 ? 1 : 0);

my $saved = File::Spec->catfile($tmp, 'libfhcore.saved');
rename($installed_lib, $saved) or die "rename $installed_lib: $!";
my ($mst, $mout, $mv) = run_installed(mode => 'valid', fixture => $opt{fixture});
ok($mst->{kind} eq 'exit' && $mst->{code} != 0 && ($mv->{error} // '') =~ /missing library/, 'installed missing library refused');
record_check(name => 'installed missing library refused', ok => ($mst->{kind} eq 'exit' && $mst->{code} != 0 && ($mv->{error} // '') =~ /missing library/) ? 1 : 0, error => $mv->{error});
rename($saved, $installed_lib) or die "rename $saved: $!";

my $corrupt = File::Spec->catfile($tmp, 'libfhcore.corrupt');
write_file($corrupt, 'not a shared library');
my ($cst, $cout, $cv) = run_installed(mode => 'valid', fixture => $opt{fixture}, lib => $corrupt);
ok($cst->{kind} eq 'exit' && $cst->{code} != 0 && defined $cv->{error}, 'installed corrupt library refused');
record_check(name => 'installed corrupt library refused', ok => ($cst->{kind} eq 'exit' && $cst->{code} != 0 && defined $cv->{error}) ? 1 : 0, error => $cv->{error});

my ($ast, $aout, $av) = run_installed(mode => 'valid', fixture => $opt{fixture}, expect_abi => '99.6');
ok($ast->{kind} eq 'exit' && $ast->{code} != 0 && ($av->{error} // '') =~ /ABI mismatch/, 'installed wrong ABI refused');
record_check(name => 'installed wrong ABI refused', ok => ($ast->{kind} eq 'exit' && $ast->{code} != 0 && ($av->{error} // '') =~ /ABI mismatch/) ? 1 : 0, error => $av->{error});

my ($est, $eout, $ev) = run_installed(mode => 'valid', fixture => $opt{fixture}, expect_engine => '0.0.0');
ok($est->{kind} eq 'exit' && $est->{code} != 0 && ($ev->{error} // '') =~ /engine mismatch/, 'installed wrong engine refused');
record_check(name => 'installed wrong engine refused', ok => ($est->{kind} eq 'exit' && $est->{code} != 0 && ($ev->{error} // '') =~ /engine mismatch/) ? 1 : 0, error => $ev->{error});

my ($gzst, $gzout, $gzr) = run_installed(mode => 'fasta_gzip', fixture => $opt{fixture});
my $gzok = $gzst->{kind} eq 'exit' && $gzst->{code} == 0
    && ($gzr->{verify}{outcome} // -1) == 0 && ($gzr->{verify}{checksum_matches} // -1) == 1;
ok($gzok, 'installed gzip FASTA valid');
record_check(name => 'installed gzip FASTA valid', ok => $gzok ? 1 : 0, %{$gzr->{verify} || {}});

my ($lmst, $lmout, $lmr) = run_installed(mode => 'limit', fixture => $opt{fixture});
my $lmok = $lmst->{kind} eq 'exit' && $lmst->{code} == 0 && ($lmr->{verify}{outcome} // -1) == 3;
ok($lmok, 'installed limit outcome is typed');
record_check(name => 'installed limit outcome typed', ok => $lmok ? 1 : 0, %{$lmr->{verify} || {}});

my ($sst, $sout, $sr) = run_installed(mode => 'stream', fixture => $opt{fixture});
my $sv = $sr->{stream} || {};
my $sok = $sst->{kind} eq 'exit' && $sst->{code} == 0
    && ($sv->{stage} // '') eq 'ok' && ($sv->{outcome} // -1) == 0
    && ($sv->{checksum_matches} // -1) == 1 && ($sv->{checksum_rc} // -1) == 0;
ok($sok, 'installed streaming verification valid');
record_check(name => 'installed streaming valid', ok => $sok ? 1 : 0, %$sv);

my ($nst, $nout, $nr) = run_installed(mode => 'stream_new_fail', fixture => $opt{fixture});
my $nv = $nr->{stream} || {};
my $nok = $nst->{kind} eq 'exit' && $nst->{code} == 0 && ($nv->{stage} // '') eq 'new'
    && ($nv->{error_code} // 0) != 0 && length($nv->{error_message} // '');
ok($nok, 'installed failed stream construction is typed');
record_check(name => 'installed failed stream construction', ok => $nok ? 1 : 0, %$nv);

my ($fst, $fout, $fr) = run_installed(mode => 'stream_feed_fail', fixture => $opt{fixture});
my $fv = $fr->{stream} || {};
my $fok = $fst->{kind} eq 'exit' && $fst->{code} == 0 && ($fv->{stage} // '') eq 'feed'
    && ($fv->{error_code} // 0) != 0 && length($fv->{error_message} // '');
ok($fok, 'installed failed stream feed is typed');
record_check(name => 'installed failed stream feed', ok => $fok ? 1 : 0, %$fv);

my ($xst, $xout, $xr) = run_installed(mode => 'stream_finish_fail', fixture => $opt{fixture});
my $xv = $xr->{stream} || {};
my $xok = $xst->{kind} eq 'exit' && $xst->{code} == 0 && ($xv->{stage} // '') eq 'finish'
    && ($xv->{error_code} // 0) != 0 && length($xv->{error_message} // '');
ok($xok, 'installed failed stream finish is typed');
record_check(name => 'installed failed stream finish', ok => $xok ? 1 : 0, %$xv);

my $lok = length($xv->{error_message} // '') > 0;
ok($lok, 'copied stream error message survives the C error free');
record_check(name => 'installed stream error message survives free', ok => $lok ? 1 : 0,
    message => $xv->{error_message});

if (defined $opt{gfa_fixture}) {
    my ($gst, $gout, $g) = run_installed(mode => 'gfa', gfa => $opt{gfa_fixture}, fixture => $opt{fixture});
    my $gok = $gst->{kind} eq 'exit' && $gst->{code} == 0
        && ($g->{verify}{outcome} // -1) == 0 && ($g->{verify}{checksum_matches} // -1) == 1;
    ok($gok, 'installed plain GFA valid') or diag($gout);
    record_check(name => 'installed GFA plain valid', ok => $gok ? 1 : 0, %{$g->{verify} || {}});

    my ($zst, $zout, $z) = run_installed(mode => 'gfa_gzip', gfa => $opt{gfa_fixture}, fixture => $opt{fixture});
    my $zok = $zst->{kind} eq 'exit' && $zst->{code} == 0
        && ($z->{verify}{outcome} // -1) == 0 && ($z->{verify}{checksum_matches} // -1) == 1;
    ok($zok, 'installed gzip GFA valid') or diag($zout);
    record_check(name => 'installed GFA gzip valid', ok => $zok ? 1 : 0, %{$z->{verify} || {}});

    my ($nst, $nout, $n) = run_installed(mode => 'nul', fixture => $opt{fixture});
    my $nok = $nst->{kind} eq 'exit' && $nst->{code} == 0 && ($n->{verify}{outcome} // -1) >= 0;
    ok($nok, 'installed NUL transport has a typed outcome');
    record_check(name => 'installed NUL transport typed', ok => $nok ? 1 : 0, %{$n->{verify} || {}});

    my ($ust, $uout, $u) = run_installed(mode => 'nonutf8', fixture => $opt{fixture});
    my $uok = $ust->{kind} eq 'exit' && $ust->{code} == 0 && ($u->{verify}{outcome} // -1) == 1;
    ok($uok, 'installed non-UTF8 header is invalid');
    record_check(name => 'installed non-UTF8 header invalid', ok => $uok ? 1 : 0, %{$u->{verify} || {}});

    my ($fst, $fout, $f) = run_installed(mode => 'foreign', fixture => $opt{fixture});
    my $fo = $f->{verify}{outcome} // -1;
    my $fok = $fst->{kind} eq 'exit' && $fst->{code} == 0 && ($fo == 1 || $fo == 2);
    ok($fok, 'installed foreign container has a typed outcome');
    record_check(name => 'installed foreign container typed', ok => $fok ? 1 : 0, outcome => $fo);

    my ($rst, $rout, $rr) = run_installed(mode => 'repeat', fixture => $opt{fixture});
    my @rep = @{$rr->{repeat} || []};
    my $rok = $rst->{kind} eq 'exit' && $rst->{code} == 0 && @rep == 3
        && !grep { ($_->{outcome} // -1) != ($rep[0]{outcome} // -2) || ($_->{checksum_matches} // -1) != ($rep[0]{checksum_matches} // -2) } @rep;
    ok($rok, 'installed repeated calls are stable');
    record_check(name => 'installed repeated calls stable', ok => $rok ? 1 : 0, outcomes => [map { $_->{outcome} } @rep]);
}

# Reinstall v2, then roll back to the saved v1 tree.
install_version('2.0');
$cwd = getcwd();
chdir $elsewhere or die "chdir: $!";
local $ENV{PERL5LIB} = join($Config{path_sep} || ':', $perl_lib, grep { length } $ORIG_PERL5LIB);
my ($ver_st, $ver_out) = run_cmd($^X, '-MLocal::FHCoreInstalled', '-e', 'print $Local::FHCoreInstalled::VERSION');
chdir $cwd or die "chdir: $!";
BAIL_OUT("v2 install check failed: $ver_out") unless $ver_st->{kind} eq 'exit' && $ver_st->{code} == 0 && $ver_out eq '2.0';
pass('v2 installed');
record_check(name => 'upgrade replaced installed module', ok => $ver_out eq '2.0' ? 1 : 0, got => $ver_out);

remove_tree($base);
make_path($base);
$cwd = getcwd();
chdir $base or die "chdir: $!";
my ($rst, $rout) = run_cmd('tar', '-xf', $snapshot);
chdir $cwd or die "chdir: $!";
chdir $elsewhere or die "chdir: $!";
$ENV{PERL5LIB} = join($Config{path_sep} || ':', $perl_lib, grep { length } $ORIG_PERL5LIB);
my ($rver_st, $rver_out) = run_cmd($^X, '-MLocal::FHCoreInstalled', '-e', 'print $Local::FHCoreInstalled::VERSION');
my ($rlib_st, $rlib_out) = run_cmd($^X, '-MDigest::SHA=sha256_hex', '-e', 'open my $f,"<:raw",$ARGV[0] or die $!; local $/; print sha256_hex(<$f>)', $installed_lib);
chdir $cwd or die "chdir: $!";
ok($rver_out eq '1.0', 'rollback restored version');
record_check(name => 'rollback version restored', ok => $rver_out eq '1.0' ? 1 : 0, got => $rver_out);
ok(($rlib_out // '') eq $cand->{sha256}, 'rollback restored library digest');
record_check(name => 'rollback library digest restored', ok => (($rlib_out // '') eq $cand->{sha256}) ? 1 : 0);

my $libc = $Config{libc} || '';
if (!$libc && -x '/usr/bin/ldd') {
    my ($lst, $lout) = run_cmd('ldd', '--version');
    $libc = (split /\n/, $lout)[0] if $lst->{kind} eq 'exit' && defined $lout;
}
$libc ||= 'NOT_RUN';
my $platform = {
    perl => "$]", archname => $Config{archname}, osname => $Config{osname}, osvers => $Config{osvers},
    ivsize => $Config{ivsize} + 0, usethreads => ($Config{usethreads} || ''),
    useithreads => ($Config{useithreads} || ''), libc => $libc,
};
$receipt->{platform} = $platform;
ok(defined $platform->{archname} && defined $platform->{osname}, 'platform identity recorded');
record_check(name => 'platform identity recorded', ok => 1, %$platform);

my $ran = Test::More->builder->current_test;
ok($ran > 0, 'non-zero checks executed');
record_check(name => 'non-zero checks executed', ok => $ran > 0 ? 1 : 0, count => $ran);

sub manifest_problems {
    my ($checks, $required, $details, $ran, $passing) = @_;
    my (%seen, @problems);
    push @problems, 'no checks executed' unless defined $ran && $ran > 0;
    push @problems, 'TAP suite is not passing' unless $passing;
    for my $c (@$checks) {
        my $name = $c->{name} // '';
        next if $name eq '';
        $seen{$name}++;
        push @problems, "duplicate check: $name" if $seen{$name} > 1;
        push @problems, "required check not ok: $name" if !$c->{ok};
    }
    for my $req (@$required) {
        push @problems, "missing required check: $req" if !$seen{$req};
    }
    for my $d (@$details) {
        my $type = $d->{type} || '';
        my $name = $d->{name} || '(unnamed)';
        push @problems, "TAP skip not allowed: $name" if $type eq 'skip';
        push @problems, "TAP todo not allowed: $name" if $type eq 'todo';
    }
    return @problems;
}

sub required_checks_satisfied {
    my $builder = eval { Test::More->builder };
    my @details = $builder ? $builder->details : ();
    my $ran = $builder ? $builder->current_test : 0;
    my $passing = $builder && $builder->is_passing ? 1 : 0;
    my @problems = manifest_problems($receipt->{checks}, \@REQUIRED_CHECKS, \@details, $ran, $passing);
    return (scalar(@problems) == 0, \@problems);
}

my $req_record = { name => 'required checks satisfied', ok => 1, problems => [] };
push @{$receipt->{checks}}, $req_record;
$seen{'required checks satisfied'}++;
my ($req_ok, $req_problems) = required_checks_satisfied();
$req_record->{ok} = $req_ok ? 1 : 0;
$req_record->{problems} = $req_problems;
ok($req_ok, 'required checks present, unique, successful, and no TAP skip/todo');
diag("required-check failure: $_") for @$req_problems;

$completed = 1;

END {
    if ($opt{receipt}) {
        my $builder = eval { Test::More->builder };
        my $ran = $builder ? $builder->current_test : 0;
        my $passing = $builder && $builder->is_passing ? 1 : 0;
        my ($req_ok, $req_problems) = eval { required_checks_satisfied() };
        $req_ok = 0 if $@;
        push @$req_problems, "required-check evaluation failed: $@" if $@;
        my $done = $completed && $ran > 0 && $passing && $req_ok;
        $receipt->{status} = $done ? 'PASS' : 'FAIL';
        $receipt->{required_check_failures} = $req_problems;
        $receipt->{tests} = { ran => $ran, passing => $passing, completed => $completed ? 1 : 0, required_checks_ok => $req_ok ? 1 : 0 };
        my $write_error;
        eval {
            open my $rfh, '>:raw', $opt{receipt} or die "cannot write receipt $opt{receipt}: $!";
            print {$rfh} JSON::PP->new->canonical->pretty->encode($receipt) or die "cannot write receipt: $!";
            close $rfh or die "cannot close receipt: $!";
            1;
        } or $write_error = $@ || 'unknown receipt write error';
        if ($write_error) { warn "receipt write failed: $write_error"; exit 1; }
        exit 1 unless $done;
    }
}

done_testing();
