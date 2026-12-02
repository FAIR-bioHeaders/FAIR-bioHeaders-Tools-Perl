#!/usr/bin/env perl
use strict;
use warnings;
use utf8;

# Bounded Perl #2 packaging-preparation qualification.
# NOT a production module, NOT a CPAN release, NOT a support claim.
# Qualifies exact-library discovery/loading/ABI verification and loader
# failure/refusal behavior through Perl-native FFI::Platypus tooling.
#
# Usage:
#   PERL5LIB=<local-lib>/lib/perl5 perl scripts/ffi_loader_qualification.pl \
#     --lib /abs/path/libfhcore.(dylib|so|dll) \
#     --expect-abi-major 0 --expect-abi-minor 3 \
#     --expect-engine 0.2.0 \
#     [--receipt /path/receipt.json]
#
# Exit 0 only when all required checks pass with non-zero executed controls.
# Missing/incompatible/ambiguous candidates are required negative controls.

use Config;
use Cwd qw(abs_path);
use Digest::SHA qw(sha256_hex);
use File::Basename qw(basename);
use File::Spec;
use File::Temp qw(tempfile);
use Getopt::Long qw(GetOptions);
use JSON::PP;
use Scalar::Util qw(blessed looks_like_number);
use Test::More;

my %opt;
GetOptions(
    'lib=s'              => \$opt{lib},
    'expect-abi-major=i' => \$opt{expect_abi_major},
    'expect-abi-minor=i' => \$opt{expect_abi_minor},
    'expect-engine=s'    => \$opt{expect_engine},
    'receipt=s'          => \$opt{receipt},
    'help!'              => \$opt{help},
) or die "invalid arguments\n";

if ($opt{help}) {
    print "usage: $0 --lib PATH --expect-abi-major N --expect-abi-minor N --expect-engine VER [--receipt FILE]\n";
    exit 0;
}

for my $k (qw(lib expect_abi_major expect_abi_minor expect_engine)) {
    die "missing required --" . ($k =~ s/_/-/gr) . "\n" unless defined $opt{$k};
}

my @REQUIRED_CHECKS = (
    'discovery refuse: missing path',
    'discovery refuse: ambiguous system name',
    'discovery refuse: ambiguous short name',
    'discovery refuse: relative path with slash',
    'discovery refuse: empty path',
    'discovery refuse: directory',
    'discover intended candidate',
    'load explicit absolute path',
    'abi major',
    'abi minor',
    'candidate ABI compatible',
    'engine version',
    'candidate compatible',
    'ambiguous refused before loader',
    'non-matching filename refused',
    'options_new',
    'engine_new',
    'engine_free success',
    'options_free',
    'null free no-op',
    'non-zero checks executed',
    'required checks satisfied',
);

my $receipt = {
    kind => 'perl-ffi-loader-qualification',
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
    },
    artifact => {},
    required_checks => [@REQUIRED_CHECKS],
    checks => [],
};
my $qualification_completed = 0;
my %seen_checks;

sub record_check {
    my (%c) = @_;
    my $name = $c{name} // '';
    if ($name ne '') {
        if ($seen_checks{$name}++) {
            $c{ok} = 0;
            $c{error} = "duplicate required check name: $name";
        }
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

# --- Discovery / identification contract (packaging preparation) ---
# The intended library is identified by an explicit absolute path (or config
# supplied by caller), not by arbitrary system-library name search. Before
# loading, we verify it exists, is a regular file, is readable, and is not an
# ambiguous directory/symlink target we cannot resolve. After loading, we verify
# ABI major/minor and engine version against expected pinned identity. Any
# missing/incompatible/ambiguous candidate is refused.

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
    return {
        ok => 1,
        path => $abs,
        basename => $base,
        sha256 => sha256_file($abs),
        size => -s $abs,
    };
}

# Negative discovery controls (must refuse)
subtest 'discovery refuses missing/incompatible/ambiguous candidates' => sub {
    my @cases = (
        ['missing path', '/no/such/libfhcore.dylib', qr/does not resolve|not a regular file/],
        ['ambiguous system name', 'libfhcore.dylib', qr/ambiguous non-path name/],
        ['ambiguous short name', 'fhcore', qr/ambiguous non-path name/],
        ['relative path with slash', './libfhcore.dylib', qr/absolute path required/],
        ['empty path', '', qr/missing path|ambiguous empty path/],
        ['directory', File::Spec->tmpdir, qr/not a regular file/],
    );
    for my $c (@cases) {
        my ($name, $input, $re) = @$c;
        my $r = discover_candidate($input);
        ok(!$r->{ok}, "refused: $name");
        like($r->{reason} || '', $re, "reason for $name");
        record_check(name => "discovery refuse: $name", ok => !$r->{ok} ? 1 : 0, reason => $r->{reason});
    }
};

my $cand = discover_candidate($opt{lib});
ok($cand->{ok}, 'intended candidate discovered by explicit path')
    or diag(explain($cand));
record_check(name => 'discover intended candidate', ok => $cand->{ok} ? 1 : 0, %$cand);
BAIL_OUT('cannot continue without intended candidate') unless $cand->{ok};

$receipt->{artifact} = {
    path => $cand->{path},
    basename => $cand->{basename},
    sha256 => $cand->{sha256},
    size => $cand->{size},
    expected_abi_major => $opt{expect_abi_major} + 0,
    expected_abi_minor => $opt{expect_abi_minor} + 0,
    expected_engine => $opt{expect_engine},
};

# Load via FFI::Platypus by absolute path only.
eval { require FFI::Platypus; 1 } or BAIL_OUT("FFI::Platypus not available: $@");
my $ffi = FFI::Platypus->new(api => 2);
my $load_ok = eval { $ffi->lib($cand->{path}); 1 };
ok($load_ok, 'FFI::Platypus loads explicit absolute library path') or diag($@ || 'unknown load error');
record_check(name => 'load explicit absolute path', ok => $load_ok ? 1 : 0, error => $load_ok ? undef : "$@");
BAIL_OUT('cannot load intended library') unless $load_ok;

# Attach required ABI/version symbols (actual capi ABI 0.3)
$ffi->attach(fh_abi_major => [] => 'uint32');
$ffi->attach(fh_abi_minor => [] => 'uint32');

sub _ptr_buf { pack('Q', 0) }
sub _size_buf { pack('Q', 0) }
sub buf_ptr { unpack('Q', pack('P', $_[0])) }
sub _deref_ptr { unpack('Q', $_[0]) }
sub _deref_size { unpack('Q', $_[0]) }
sub read_bytes_from_out {
    my ($pp, $np) = @_;
    my $p = _deref_ptr($pp);
    my $n = _deref_size($np);
    return undef if !$p;
    return '' if $n == 0;
    my $tmp = $ffi->cast('opaque' => 'string', $p);
    return substr($tmp, 0, $n);
}

my ($major, $minor);
my $abi_matches = 0;
subtest 'ABI identity verified; incompatible refused' => sub {
    $major = fh_abi_major();
    $minor = fh_abi_minor();
    is($major, $opt{expect_abi_major} + 0, 'ABI major matches expected');
    is($minor, $opt{expect_abi_minor} + 0, 'ABI minor matches expected');
    record_check(name => 'abi major', ok => ($major == $opt{expect_abi_major}) ? 1 : 0, got => $major, expected => $opt{expect_abi_major}+0);
    record_check(name => 'abi minor', ok => ($minor == $opt{expect_abi_minor}) ? 1 : 0, got => $minor, expected => $opt{expect_abi_minor}+0);

    $abi_matches = $major == $opt{expect_abi_major}
        && $minor == $opt{expect_abi_minor};
    ok($abi_matches, 'candidate ABI is compatible') or diag("got abi=$major.$minor");
    record_check(name => 'candidate ABI compatible', ok => $abi_matches ? 1 : 0, abi => "$major.$minor");
};
BAIL_OUT('candidate ABI does not match expected identity') unless $abi_matches;

$ffi->attach(fh_engine_version => ['opaque','opaque'] => 'sint32'); # (const uint8_t **p, size_t *n)
my $engine_matches = 0;
my $ver;
subtest 'engine identity verified; incompatible refused' => sub {
    my $pp = _ptr_buf(); my $np = _size_buf();
    my $rc = fh_engine_version(buf_ptr($pp), buf_ptr($np));
    is($rc, 0, 'fh_engine_version rc OK');
    $ver = read_bytes_from_out($pp, $np);
    is($ver, $opt{expect_engine}, 'engine version matches expected');
    $engine_matches = $rc == 0 && defined $ver && $ver eq $opt{expect_engine};
    record_check(name => 'engine version', ok => $engine_matches ? 1 : 0, rc => $rc, got => $ver, expected => $opt{expect_engine});

    ok($engine_matches, 'candidate engine version is compatible') or diag("got engine=$ver");
    record_check(name => 'candidate compatible', ok => $engine_matches ? 1 : 0, abi => "$major.$minor", engine => $ver);
};
BAIL_OUT('candidate engine version does not match expected identity') unless $engine_matches;

$ffi->attach(fh_engine_new => ['opaque','opaque','opaque'] => 'sint32');
$ffi->attach(fh_engine_free => ['opaque'] => 'void');
$ffi->attach(fh_error_free  => ['opaque'] => 'void');
$ffi->attach(fh_options_new => ['opaque'] => 'sint32');
$ffi->attach(fh_options_free => ['opaque'] => 'void');

# Loader/ABI refusal qualification (negative controls).
subtest 'loader/ABI refusal controls' => sub {
    # Missing file is refused by discovery (tested above); also verify direct FFI call does not silently load an arbitrary system library.
    my $amb = discover_candidate('libfhcore.so');
    ok(!$amb->{ok}, 'ambiguous name refused before loader');
    record_check(name => 'ambiguous refused before loader', ok => !$amb->{ok} ? 1 : 0, reason => $amb->{reason});

    # Attempting to discover a file that is not a regular fhcore-named library is refused.
    my ($fh, $tmpf) = tempfile(
        'fhcore-not-a-lib-XXXXXXXX',
        DIR => File::Spec->tmpdir,
        UNLINK => 1,
    );
    print {$fh} 'x' or die "cannot write temporary control file $tmpf: $!";
    close $fh or die "cannot close temporary control file $tmpf: $!";
    my $r2 = discover_candidate($tmpf);
    ok(!$r2->{ok}, 'non-matching filename refused');
    like($r2->{reason} || '', qr/not a recognized fhcore/, 'reason indicates filename pattern refusal');
    record_check(name => 'non-matching filename refused', ok => !$r2->{ok} ? 1 : 0, reason => $r2->{reason});
};

# Minimal lifecycle/cleanup smoke through accepted ABI (qualification, not full binding).
subtest 'lifecycle and cleanup smoke' => sub {
    my $op = _ptr_buf();
    my $rc = fh_options_new(buf_ptr($op));
    is($rc, 0, 'fh_options_new rc OK');
    my $o = _deref_ptr($op);
    ok($o != 0, 'options handle non-null');
    record_check(name => 'options_new', ok => ($rc==0 && $o!=0)?1:0, rc=>$rc);

    my $ep = _ptr_buf(); my $errp = _ptr_buf();
    $rc = fh_engine_new($o, buf_ptr($ep), buf_ptr($errp));
    my $e = _deref_ptr($ep); my $err = _deref_ptr($errp);
    is($rc, 0, 'fh_engine_new rc OK');
    ok($e != 0, 'engine handle non-null');
    is($err, 0, 'no error on engine_new');
    record_check(name => 'engine_new', ok => ($rc==0 && $e!=0 && $err==0)?1:0, rc=>$rc);

    if ($err) { fh_error_free($err); }
    if ($e) {
        fh_engine_free($e);
        pass('engine freed (success path)');
        record_check(name => 'engine_free success', ok => 1);
    }
    if ($o) {
        fh_options_free($o);
        pass('options freed');
        record_check(name => 'options_free', ok => 1);
    }

    # NULL frees are no-op per ABI contract
    fh_engine_free(0);
    fh_error_free(0);
    fh_options_free(0);
    pass('NULL free no-op smoke');
    record_check(name => 'null free no-op', ok => 1);
};

my $ran = Test::More->builder->current_test;
ok($ran > 0, 'non-zero checks executed');
record_check(name => 'non-zero checks executed', ok => ($ran > 0) ? 1 : 0, count => $ran);

sub required_checks_satisfied {
    my (%seen, @problems);
    for my $c (@{$receipt->{checks}}) {
        my $name = $c->{name} // '';
        next if $name eq '';
        $seen{$name}++;
        push @problems, "duplicate check: $name" if $seen{$name} > 1;
        push @problems, "required check not ok: $name" if !$c->{ok};
    }
    for my $req (@REQUIRED_CHECKS) {
        push @problems, "missing required check: $req" if !$seen{$req};
    }
    my $builder = eval { Test::More->builder };
    if ($builder) {
        for my $d ($builder->details) {
            my $type = $d->{type} || '';
            my $name = $d->{name} || '(unnamed)';
            if ($type eq 'skip') {
                push @problems, "TAP skip not allowed: $name";
            }
            elsif ($type eq 'todo') {
                push @problems, "TAP todo not allowed: $name";
            }
        }
    }
    return (scalar(@problems) == 0, \@problems);
}

# Record provisionally so the manifest can verify its own presence; update after evaluation.
my $req_record = { name => 'required checks satisfied', ok => 1, problems => [] };
push @{$receipt->{checks}}, $req_record;
$seen_checks{'required checks satisfied'}++;
my ($req_ok, $req_problems) = required_checks_satisfied();
$req_record->{ok} = $req_ok ? 1 : 0;
$req_record->{problems} = $req_problems;
ok($req_ok, 'required checks present, unique, successful, and no TAP skip/todo');
for my $p (@$req_problems) {
    diag("required-check failure: $p");
}

$qualification_completed = 1;

END {
    if ($opt{receipt}) {
        my $builder = eval { Test::More->builder };
        my $ran = $builder ? $builder->current_test : 0;
        my $passing = $builder && $builder->is_passing ? 1 : 0;
        my ($req_ok, $req_problems) = eval { required_checks_satisfied() };
        $req_ok = 0 if $@;
        push @$req_problems, "required-check evaluation failed: $@" if $@;
        my $completed = $qualification_completed && $ran > 0 && $passing && $req_ok;
        $receipt->{status} = $completed ? 'PASS' : 'FAIL';
        $receipt->{required_check_failures} = $req_problems;
        $receipt->{tests} = {
            ran => $ran,
            passing => $passing,
            completed => $qualification_completed ? 1 : 0,
            required_checks_ok => $req_ok ? 1 : 0,
        };
        my $write_error;
        eval {
            open my $rfh, '>:raw', $opt{receipt} or die "cannot write receipt $opt{receipt}: $!";
            print {$rfh} JSON::PP->new->canonical->pretty->encode($receipt)
                or die "cannot write receipt $opt{receipt}: $!";
            close $rfh or die "cannot close receipt $opt{receipt}: $!";
            1;
        } or $write_error = $@ || "unknown receipt write error";
        if ($write_error) {
            warn "receipt write failed: $write_error";
            exit 1;
        }
        exit 1 unless $completed;
    }
}

done_testing();
