#!/usr/bin/env perl
use strict;
use warnings;
use utf8;

# Bounded Perl #2 acceptance probe: FASTA verification through the shared C ABI.
# NOT a production module, NOT a CPAN release, NOT a support claim.
#
# Exercises read/verify semantics through FFI::Platypus against one exact
# libfhcore artifact and records typed outcomes, ownership and refusal controls.
#
# Usage:
#   PERL5LIB=<local-lib>/lib/perl5 perl scripts/ffi_fasta_verification.pl \
#     --lib /abs/path/libfhcore.(dylib|so|dll) \
#     --fixture /abs/path/valid.fhr.fasta \
#     --expect-abi-major 0 --expect-abi-minor 6 --expect-engine 0.6.0 \
#     [--receipt /path/receipt.json]
#
# Exit 0 only when all required checks pass with non-zero executed controls.

use Config;
use Cwd qw(abs_path);
use Digest::SHA qw(sha256_hex);
use File::Basename qw(basename);
use Getopt::Long qw(GetOptions);
use IO::Compress::Gzip qw(gzip);
use JSON::PP;
use Test::More;

my %opt;
GetOptions(
    'lib=s'              => \$opt{lib},
    'fixture=s'          => \$opt{fixture},
    'gfa-fixture=s'      => \$opt{gfa_fixture},
    'expect-abi-major=i' => \$opt{expect_abi_major},
    'expect-abi-minor=i' => \$opt{expect_abi_minor},
    'expect-engine=s'    => \$opt{expect_engine},
    'receipt=s'          => \$opt{receipt},
    'help!'              => \$opt{help},
) or die "invalid arguments\n";

if ($opt{help}) {
    print "usage: $0 --lib PATH --fixture PATH --expect-abi-major N --expect-abi-minor N --expect-engine VER [--receipt FILE]\n";
    exit 0;
}

for my $k (qw(lib fixture expect_abi_major expect_abi_minor expect_engine)) {
    die "missing required --" . ($k =~ s/_/-/gr) . "\n" unless defined $opt{$k};
}

my @REQUIRED_CHECKS = (
    'discover intended candidate',
    'load explicit absolute path',
    'abi major',
    'abi minor',
    'candidate ABI compatible',
    'engine version',
    'candidate compatible',
    'options_new',
    'engine_new',
    'valid bytes: outcome valid',
    'valid bytes: checksum matches',
    'valid bytes: selection release',
    'valid bytes: checksum stated equals computed',
    'valid file: outcome valid',
    'changed byte: outcome invalid',
    'changed byte: checksum mismatch',
    'changed byte: checksum layer failed',
    'changed byte: diagnostic present',
    'malformed input: outcome invalid',
    'malformed input: diagnostic present',
    'embedded NUL: typed outcome',
    'wide character input: refused before engine call',
    'non-UTF8 header byte: outcome invalid',
    'non-UTF8 header byte: diagnostic present',
    'foreign container: typed outcome',
    'limit outcome: limit',
    'result free success',
    'null free no-op',
    'non-zero checks executed',
    'required checks satisfied',
);
my @STREAM_CHECKS = (
    'streaming: new succeeds',
    'streaming: feed succeeds',
    'streaming: finish succeeds',
    'streaming: outcome matches one-shot',
    'streaming: checksum matches',
    'streaming: stream and result freed',
);
my @GFA_CHECKS = (
    'gfa plain: outcome valid',
    'gfa plain: checksum matches',
    'gfa gzip: outcome valid',
    'gfa gzip: checksum matches',
    'gfa changed byte: outcome invalid',
    'gfa changed byte: checksum mismatch',
);
push @REQUIRED_CHECKS, @STREAM_CHECKS;
push @REQUIRED_CHECKS, @GFA_CHECKS if defined $opt{gfa_fixture};

my $receipt = {
    kind => 'perl-ffi-fasta-verification',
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
    fixture => {},
    required_checks => [@REQUIRED_CHECKS],
    checks => [],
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

my $cand = discover_candidate($opt{lib});
ok($cand->{ok}, 'intended candidate discovered by explicit path') or diag(explain($cand));
record_check(name => 'discover intended candidate', ok => $cand->{ok} ? 1 : 0, %$cand);
BAIL_OUT('cannot continue without intended candidate') unless $cand->{ok};

my $fixture_sha = sha256_file($opt{fixture});
my $fixture_bytes = slurp_raw($opt{fixture});
$receipt->{fixture} = { path => $opt{fixture}, sha256 => $fixture_sha, size => length $fixture_bytes };
if (defined $opt{gfa_fixture}) {
    my $gfa = slurp_raw($opt{gfa_fixture});
    $receipt->{gfa_fixture} = { path => $opt{gfa_fixture}, sha256 => sha256_file($opt{gfa_fixture}), size => length $gfa };
}
$receipt->{artifact} = {
    path => $cand->{path}, basename => $cand->{basename}, sha256 => $cand->{sha256}, size => $cand->{size},
    expected_abi_major => $opt{expect_abi_major} + 0,
    expected_abi_minor => $opt{expect_abi_minor} + 0,
    expected_engine => $opt{expect_engine},
};

eval { require FFI::Platypus; 1 } or BAIL_OUT("FFI::Platypus not available: $@");
my $ffi = FFI::Platypus->new(api => 2);
my $load_ok = eval { $ffi->lib($cand->{path}); 1 };
ok($load_ok, 'FFI::Platypus loads explicit absolute library path') or diag($@ || 'unknown load error');
record_check(name => 'load explicit absolute path', ok => $load_ok ? 1 : 0, error => $load_ok ? undef : "$@");
BAIL_OUT('cannot load intended library') unless $load_ok;

$ffi->attach(fh_abi_major => [] => 'uint32');
$ffi->attach(fh_abi_minor => [] => 'uint32');
$ffi->attach(fh_engine_version => ['opaque', 'opaque'] => 'sint32');
$ffi->attach(fh_options_new => ['opaque'] => 'sint32');
$ffi->attach(fh_options_free => ['opaque'] => 'void');
$ffi->attach(fh_options_set_limit => ['opaque', 'sint32', 'uint64'] => 'sint32');
$ffi->attach(fh_engine_new => ['opaque', 'opaque', 'opaque'] => 'sint32');
$ffi->attach(fh_engine_free => ['opaque'] => 'void');
$ffi->attach(fh_error_free => ['opaque'] => 'void');
$ffi->attach(fh_error_code => ['opaque'] => 'sint32');
$ffi->attach(fh_error_message => ['opaque', 'opaque', 'opaque'] => 'sint32');
$ffi->attach(fh_verify_bytes => ['opaque', 'sint32', 'sint32', 'opaque', 'size_t', 'opaque', 'opaque'] => 'sint32');
$ffi->attach(fh_verify_file => ['opaque', 'sint32', 'sint32', 'opaque', 'size_t', 'opaque', 'opaque'] => 'sint32');
$ffi->attach(fh_result_free => ['opaque'] => 'void');
$ffi->attach(fh_result_outcome => ['opaque'] => 'sint32');
$ffi->attach(fh_result_checksum => ['opaque', 'sint32', 'opaque', 'opaque'] => 'sint32');
$ffi->attach(fh_result_checksum_matches => ['opaque', 'opaque'] => 'sint32');
$ffi->attach(fh_result_layer_status => ['opaque', 'sint32', 'opaque', 'opaque', 'opaque'] => 'sint32');
$ffi->attach(fh_result_selection => ['opaque', 'sint32', 'opaque', 'opaque'] => 'sint32');
$ffi->attach(fh_result_provenance => ['opaque', 'sint32', 'opaque', 'opaque'] => 'sint32');
$ffi->attach(fh_result_diagnostic_count => ['opaque'] => 'size_t');
$ffi->attach(fh_diag_text => ['opaque', 'size_t', 'sint32', 'opaque', 'opaque'] => 'sint32');
$ffi->attach(fh_stream_new => ['opaque', 'sint32', 'sint32', 'opaque', 'opaque'] => 'sint32');
$ffi->attach(fh_stream_feed => ['opaque', 'opaque', 'size_t', 'opaque', 'opaque'] => 'sint32');
$ffi->attach(fh_stream_finish => ['opaque', 'opaque', 'opaque'] => 'sint32');
$ffi->attach(fh_stream_free => ['opaque'] => 'void');

use constant { FH_OP_VALIDATE => 0, FH_OP_VERIFY => 1, FH_C_AUTO => 0, FH_C_FASTA => 1, FH_C_METADATA_JSON => 6,
    FH_OUTCOME_VALID => 0, FH_OUTCOME_INVALID => 1, FH_OUTCOME_UNSUPPORTED => 2, FH_OUTCOME_LIMIT => 3,
    FH_LAYER_CHECKSUM => 5, FH_STATUS_PASS => 0, FH_STATUS_FAIL => 1,
    FH_SEL_RELEASE => 1, FH_CK_STATED => 0, FH_CK_COMPUTED => 1, FH_LIMIT_HEADER_BYTES => 0 };

sub ptr_buf { pack('Q', 0) }
sub buf_ptr { unpack('Q', pack('P', $_[0])) }
sub deref_ptr { unpack('Q', $_[0]) }
sub read_out {
    my ($pp, $np) = @_;
    my $p = deref_ptr($pp);
    my $n = unpack('Q', $np);
    return undef if !$p;
    return '' if $n == 0;
    my $tmp = $ffi->cast('opaque' => 'string', $p);
    return substr($tmp, 0, $n);
}

my ($major, $minor, $ver, $abi_ok, $engine_ok);
subtest 'ABI and engine identity' => sub {
    $major = fh_abi_major();
    $minor = fh_abi_minor();
    is($major, $opt{expect_abi_major} + 0, 'ABI major matches');
    is($minor, $opt{expect_abi_minor} + 0, 'ABI minor matches');
    record_check(name => 'abi major', ok => ($major == $opt{expect_abi_major}) ? 1 : 0, got => $major);
    record_check(name => 'abi minor', ok => ($minor == $opt{expect_abi_minor}) ? 1 : 0, got => $minor);
    $abi_ok = $major == $opt{expect_abi_major} && $minor == $opt{expect_abi_minor};
    ok($abi_ok, 'candidate ABI is compatible');
    record_check(name => 'candidate ABI compatible', ok => $abi_ok ? 1 : 0, abi => "$major.$minor");

    my $pp = ptr_buf(); my $np = ptr_buf();
    my $rc = fh_engine_version(buf_ptr($pp), buf_ptr($np));
    $ver = $rc == 0 ? read_out($pp, $np) : undef;
    is($ver, $opt{expect_engine}, 'engine version matches');
    $engine_ok = $rc == 0 && defined $ver && $ver eq $opt{expect_engine};
    record_check(name => 'engine version', ok => $engine_ok ? 1 : 0, rc => $rc, got => $ver);
    ok($engine_ok, 'candidate engine is compatible');
    record_check(name => 'candidate compatible', ok => $engine_ok ? 1 : 0, abi => "$major.$minor", engine => $ver);
};
BAIL_OUT('candidate ABI does not match expected identity') unless $abi_ok;
BAIL_OUT('candidate engine does not match expected identity') unless $engine_ok;

my ($opts, $engine);
subtest 'engine creation' => sub {
    my $op = ptr_buf();
    my $rc = fh_options_new(buf_ptr($op));
    $opts = deref_ptr($op);
    is($rc, 0, 'fh_options_new rc OK');
    ok($opts != 0, 'options handle non-null');
    record_check(name => 'options_new', ok => ($rc == 0 && $opts != 0) ? 1 : 0, rc => $rc);

    my $ep = ptr_buf(); my $errp = ptr_buf();
    $rc = fh_engine_new($opts, buf_ptr($ep), buf_ptr($errp));
    $engine = deref_ptr($ep);
    my $err = deref_ptr($errp);
    is($rc, 0, 'fh_engine_new rc OK');
    ok($engine != 0, 'engine handle non-null');
    is($err, 0, 'no error on engine_new');
    record_check(name => 'engine_new', ok => ($rc == 0 && $engine != 0 && $err == 0) ? 1 : 0, rc => $rc);
    fh_error_free($err) if $err;
};
BAIL_OUT('cannot continue without an engine') unless $engine;

# Mirror the accepted Perl mapping: byte inputs are copied and downgraded;
# wide characters are refused before the engine call, never transcoded.
sub to_octets {
    my ($text) = @_;
    my $copy = $text;
    die "InvalidArgument: wide characters in input\n" unless utf8::downgrade($copy, 1);
    return $copy;
}

# A stream-control step is accepted only on a successful rc, a real
# handle/result and no error handle.
sub stream_step_ok {
    my ($rc, $valid, $err) = @_;
    return ($rc == 0 && $valid && !$err) ? 1 : 0;
}

sub verify_bytes {
    my ($eng, $op, $c, $data) = @_;
    my $octets = to_octets($data);
    my $rp = ptr_buf(); my $errp = ptr_buf();
    my $rc = fh_verify_bytes($eng, $op, $c, buf_ptr($octets), length($octets), buf_ptr($rp), buf_ptr($errp));
    return { rc => $rc, result => deref_ptr($rp), error => deref_ptr($errp) };
}

sub verify_file {
    my ($eng, $op, $c, $path) = @_;
    my $rp = ptr_buf(); my $errp = ptr_buf();
    my $rc = fh_verify_file($eng, $op, $c, buf_ptr($path), length($path), buf_ptr($rp), buf_ptr($errp));
    return { rc => $rc, result => deref_ptr($rp), error => deref_ptr($errp) };
}

sub read_i32 {
    my ($fn, $res) = @_;
    my $buf = pack('i', 0);
    my $rc = $fn->($res, buf_ptr($buf));
    return ($rc, unpack('i', $buf));
}

my %results;
my ($one_shot_outcome, $one_shot_tri);
subtest 'valid FASTA bytes and file' => sub {
    my $r = verify_bytes($engine, FH_OP_VERIFY, FH_C_AUTO, $fixture_bytes);
    is($r->{rc}, 0, 'valid bytes rc OK') or diag('error code ' . ($r->{error} ? fh_error_code($r->{error}) : 'none'));
    ok($r->{result} != 0, 'valid bytes result non-null');
    my $outcome = fh_result_outcome($r->{result});
    is($outcome, FH_OUTCOME_VALID, 'outcome valid');
    record_check(name => 'valid bytes: outcome valid', ok => $outcome == FH_OUTCOME_VALID ? 1 : 0, outcome => $outcome);
    $one_shot_outcome = $outcome;

    my ($trc, $tri) = read_i32(\&fh_result_checksum_matches, $r->{result});
    $one_shot_tri = $tri;
    is($trc, 0, 'checksum tri rc OK');
    is($tri, 1, 'checksum matched');
    record_check(name => 'valid bytes: checksum matches', ok => ($trc == 0 && $tri == 1) ? 1 : 0, tri => $tri);

    my $sp = ptr_buf(); my $sn = ptr_buf();
    my $src = fh_result_selection($r->{result}, FH_SEL_RELEASE, buf_ptr($sp), buf_ptr($sn));
    my $release = $src == 0 ? read_out($sp, $sn) : undef;
    ok(defined $release && length $release, 'selection release present');
    record_check(name => 'valid bytes: selection release', ok => (defined $release && length $release) ? 1 : 0, release => $release);

    my (@ck);
    for my $f (FH_CK_STATED, FH_CK_COMPUTED) {
        my $pp = ptr_buf(); my $np = ptr_buf();
        my $rc = fh_result_checksum($r->{result}, $f, buf_ptr($pp), buf_ptr($np));
        push @ck, $rc == 0 ? read_out($pp, $np) : undef;
    }
    ok(defined $ck[0] && defined $ck[1] && $ck[0] eq $ck[1], 'stated checksum equals computed');
    record_check(name => 'valid bytes: checksum stated equals computed', ok => (defined $ck[0] && $ck[1] && $ck[0] eq $ck[1]) ? 1 : 0);

    my $f = verify_file($engine, FH_OP_VERIFY, FH_C_AUTO, $opt{fixture});
    my $fout = $f->{result} ? fh_result_outcome($f->{result}) : -1;
    is($f->{rc}, 0, 'valid file rc OK');
    is($fout, FH_OUTCOME_VALID, 'file outcome valid');
    record_check(name => 'valid file: outcome valid', ok => ($f->{rc} == 0 && $fout == FH_OUTCOME_VALID) ? 1 : 0, outcome => $fout);

    $results{valid} = $r;
    $results{valid_file} = $f;
};

subtest 'changed byte: checksum failure' => sub {
    my $tampered = $fixture_bytes;
    # Flip one sequence base after the header and record lines, preserving length.
    my $gt = index($tampered, "\n>");
    $gt = 0 if $gt < 0 && substr($tampered, 0, 1) eq '>';
    die "no sequence record to change" if $gt < 0;
    my $nl = index($tampered, "\n", $gt + 1);
    die "no sequence base to change" if $nl < 0 || $nl + 1 >= length $tampered;
    my $pos = $nl + 1;
    substr($tampered, $pos, 1) = substr($tampered, $pos, 1) eq 'A' ? 'C' : 'A';
    my $r = verify_bytes($engine, FH_OP_VERIFY, FH_C_AUTO, $tampered);
    is($r->{rc}, 0, 'tampered rc OK');
    my $outcome = $r->{result} ? fh_result_outcome($r->{result}) : -1;
    is($outcome, FH_OUTCOME_INVALID, 'outcome invalid');
    record_check(name => 'changed byte: outcome invalid', ok => $outcome == FH_OUTCOME_INVALID ? 1 : 0, outcome => $outcome);

    my ($trc, $tri) = read_i32(\&fh_result_checksum_matches, $r->{result});
    is($tri, 0, 'checksum mismatch reported');
    record_check(name => 'changed byte: checksum mismatch', ok => ($trc == 0 && $tri == 0) ? 1 : 0, tri => $tri);

    my $status_buf = pack('i', -1); my $rp = ptr_buf(); my $rn = ptr_buf();
    my $lrc = fh_result_layer_status($r->{result}, FH_LAYER_CHECKSUM, buf_ptr($status_buf), buf_ptr($rp), buf_ptr($rn));
    my $status = unpack('i', $status_buf);
    is($status, FH_STATUS_FAIL, 'checksum layer failed');
    record_check(name => 'changed byte: checksum layer failed', ok => ($lrc == 0 && $status == FH_STATUS_FAIL) ? 1 : 0, status => $status);

    my $count = fh_result_diagnostic_count($r->{result});
    my ($dp, $dn) = (ptr_buf(), ptr_buf());
    my $drc = $count ? fh_diag_text($r->{result}, 0, 0, buf_ptr($dp), buf_ptr($dn)) : -1;
    my $code = $drc == 0 ? read_out($dp, $dn) : undef;
    ok($count >= 1 && defined $code && length $code, 'diagnostic present');
    record_check(name => 'changed byte: diagnostic present', ok => ($count >= 1 && defined $code && length $code) ? 1 : 0, count => $count, code => $code);
    $results{tampered} = $r;
};

subtest 'malformed input' => sub {
    my $bad = $fixture_bytes;
    $bad =~ s/\A;~schema:/schema:/ or die 'no schema header line';
    my $r = verify_bytes($engine, FH_OP_VERIFY, FH_C_AUTO, $bad);
    is($r->{rc}, 0, 'malformed rc OK (verdict, not crash)');
    my $outcome = $r->{result} ? fh_result_outcome($r->{result}) : -1;
    is($outcome, FH_OUTCOME_INVALID, 'malformed outcome invalid');
    record_check(name => 'malformed input: outcome invalid', ok => $outcome == FH_OUTCOME_INVALID ? 1 : 0, outcome => $outcome);
    my $count = $r->{result} ? fh_result_diagnostic_count($r->{result}) : 0;
    ok($count >= 1, 'malformed diagnostic present');
    record_check(name => 'malformed input: diagnostic present', ok => $count >= 1 ? 1 : 0, count => $count);
    $results{malformed} = $r;
};

subtest 'byte boundaries: embedded NUL and non-UTF8 header' => sub {
    my $nul = $fixture_bytes;
    $nul =~ s/(\n[ACGTN]+)/$1\0/x or die 'no sequence line';
    my $r = verify_bytes($engine, FH_OP_VERIFY, FH_C_AUTO, $nul);
    my $outcome = $r->{result} ? fh_result_outcome($r->{result}) : -1;
    ok($r->{rc} == 0 && $outcome >= 0, 'embedded NUL returns a typed outcome without crashing');
    record_check(name => 'embedded NUL: typed outcome', ok => ($r->{rc} == 0 && $outcome >= 0) ? 1 : 0, outcome => $outcome);
    $results{nul} = $r;

    my $wide_ok = eval { to_octets("\x{100}FASTA"); 1 } ? 0 : 1;
    ok($wide_ok, 'wide character input is refused before the engine call');
    record_check(name => 'wide character input: refused before engine call', ok => $wide_ok);

    my $bad = $fixture_bytes;
    $bad =~ s/(;~genome: )/$1\xff/ or die 'no genome line';
    my $u = verify_bytes($engine, FH_OP_VERIFY, FH_C_AUTO, $bad);
    my $uout = $u->{result} ? fh_result_outcome($u->{result}) : -1;
    is($uout, FH_OUTCOME_INVALID, 'non-UTF8 header outcome invalid');
    record_check(name => 'non-UTF8 header byte: outcome invalid', ok => $uout == FH_OUTCOME_INVALID ? 1 : 0, outcome => $uout);
    my $count = $u->{result} ? fh_result_diagnostic_count($u->{result}) : 0;
    ok($count >= 1, 'non-UTF8 header diagnostic present');
    record_check(name => 'non-UTF8 header byte: diagnostic present', ok => $count >= 1 ? 1 : 0, count => $count);
    $results{nonutf8} = $u;
};

subtest 'foreign container is a typed outcome' => sub {
    my $r = verify_bytes($engine, FH_OP_VALIDATE, FH_C_METADATA_JSON, $fixture_bytes);
    my $outcome = $r->{result} ? fh_result_outcome($r->{result}) : -1;
    my $count = $r->{result} ? fh_result_diagnostic_count($r->{result}) : 0;
    ok($r->{rc} == 0 && ($outcome == FH_OUTCOME_INVALID || $outcome == FH_OUTCOME_UNSUPPORTED) && $count >= 1,
        'foreign container returns invalid/unsupported with a diagnostic');
    record_check(name => 'foreign container: typed outcome', ok => ($r->{rc} == 0 && ($outcome == FH_OUTCOME_INVALID || $outcome == FH_OUTCOME_UNSUPPORTED)) ? 1 : 0, outcome => $outcome, diagnostics => $count);
    $results{foreign} = $r;
};

subtest 'limit outcome' => sub {
    my $op = ptr_buf();
    my $orc = fh_options_new(buf_ptr($op));
    my $lo = deref_ptr($op);
    my $lrc = fh_options_set_limit($lo, FH_LIMIT_HEADER_BYTES, 8);
    my $ep = ptr_buf(); my $errp = ptr_buf();
    my $erc = fh_engine_new($lo, buf_ptr($ep), buf_ptr($errp));
    my $le = deref_ptr($ep);
    my $r = $le ? verify_bytes($le, FH_OP_VERIFY, FH_C_AUTO, $fixture_bytes) : { rc => -1 };
    my $outcome = $r->{result} ? fh_result_outcome($r->{result}) : -1;
    is($outcome, FH_OUTCOME_LIMIT, 'small header limit yields limit outcome');
    record_check(name => 'limit outcome: limit', ok => $outcome == FH_OUTCOME_LIMIT ? 1 : 0, outcome => $outcome);
    fh_result_free($r->{result}) if $r->{result};
    my $lerr = deref_ptr($errp);
    fh_error_free($lerr) if $lerr;
    fh_engine_free($le) if $le;
    fh_options_free($lo) if $lo;
};


subtest 'streaming FASTA matches one-shot' => sub {
    my $sp = ptr_buf(); my $errp = ptr_buf();
    my $check_step = sub {
        my ($name, $rc, $valid) = @_;
        my $err = deref_ptr($errp);
        my $code = $err ? fh_error_code($err) : undef;
        fh_error_free($err) if $err;
        $errp = ptr_buf();
        my $ok = stream_step_ok($rc, $valid, $err);
        ok($ok, "streaming $name succeeds") or diag("rc=$rc; error code=" . ($code // 'none'));
        record_check(name => "streaming: $name succeeds", ok => $ok ? 1 : 0,
            rc => $rc, error_code => $code);
        return $ok;
    };
    my $rc = fh_stream_new($engine, FH_OP_VERIFY, FH_C_AUTO, buf_ptr($sp), buf_ptr($errp));
    my $stream = deref_ptr($sp);
    if (!$check_step->('new', $rc, $stream)) {
        fh_stream_free($stream) if $stream;
        return;
    }
    my $feed_rc = 0;
    for (my $off = 0; $off < length $fixture_bytes; $off += 97) {
        my $chunk = substr($fixture_bytes, $off, 97);
        my $complete = pack('i', 0);
        $feed_rc = fh_stream_feed($stream, buf_ptr($chunk), length $chunk, buf_ptr($complete), buf_ptr($errp));
        last if $feed_rc != 0 || deref_ptr($errp);
    }
    if (!$check_step->('feed', $feed_rc, 1)) {
        fh_stream_free($stream);
        return;
    }
    my $rp = ptr_buf();
    $rc = fh_stream_finish($stream, buf_ptr($rp), buf_ptr($errp));
    my $res = deref_ptr($rp);
    if (!$check_step->('finish', $rc, $res)) {
        fh_result_free($res) if $res;
        fh_stream_free($stream);
        return;
    }
    my $outcome = $res ? fh_result_outcome($res) : -1;
    is($outcome, $one_shot_outcome, 'stream outcome equals one-shot');
    record_check(name => 'streaming: outcome matches one-shot', ok => $outcome == $one_shot_outcome ? 1 : 0,
        stream => $outcome, one_shot => $one_shot_outcome);
    my ($trc, $tri) = $res ? read_i32(\&fh_result_checksum_matches, $res) : (-1, -1);
    is($trc, 0, 'stream checksum accessor rc OK');
    is($tri, $one_shot_tri, 'stream checksum equals one-shot') if $trc == 0;
    record_check(name => 'streaming: checksum matches', ok => $trc == 0 && $tri == $one_shot_tri ? 1 : 0,
        stream => $tri, one_shot => $one_shot_tri);
    my $freed = 0;
    if ($res) { fh_result_free($res); $freed++ }
    if ($stream) { fh_stream_free($stream); $freed++ }
    is($freed, 2, 'stream and result freed');
    record_check(name => 'streaming: stream and result freed', ok => $freed == 2 ? 1 : 0);
    fh_stream_free(0);
};

if (defined $opt{gfa_fixture}) {
    subtest 'GFA plain, gzip and changed byte' => sub {
        my $gfa = slurp_raw($opt{gfa_fixture});

        my $plain = verify_bytes($engine, FH_OP_VERIFY, FH_C_AUTO, $gfa);
        my $pout = $plain->{result} ? fh_result_outcome($plain->{result}) : -1;
        is($pout, FH_OUTCOME_VALID, 'plain GFA outcome valid');
        record_check(name => 'gfa plain: outcome valid', ok => $pout == FH_OUTCOME_VALID ? 1 : 0, outcome => $pout);
        my ($prc, $ptri) = $plain->{result} ? read_i32(\&fh_result_checksum_matches, $plain->{result}) : (-1, -1);
        is($ptri, 1, 'plain GFA checksum matches');
        record_check(name => 'gfa plain: checksum matches', ok => $ptri == 1 ? 1 : 0, tri => $ptri);
        $results{gfa_plain} = $plain;

        my $gz = '';
        gzip(\$gfa => \$gz) or die "gzip failed: $IO::Compress::Gzip::GzipError";
        my $zipped = verify_bytes($engine, FH_OP_VERIFY, FH_C_AUTO, $gz);
        my $zout = $zipped->{result} ? fh_result_outcome($zipped->{result}) : -1;
        is($zout, FH_OUTCOME_VALID, 'gzip GFA outcome valid');
        record_check(name => 'gfa gzip: outcome valid', ok => $zout == FH_OUTCOME_VALID ? 1 : 0, outcome => $zout);
        my ($zrc, $ztri) = $zipped->{result} ? read_i32(\&fh_result_checksum_matches, $zipped->{result}) : (-1, -1);
        is($ztri, 1, 'gzip GFA checksum matches');
        record_check(name => 'gfa gzip: checksum matches', ok => $ztri == 1 ? 1 : 0, tri => $ztri);
        $results{gfa_gzip} = $zipped;

        my $tampered = $gfa;
        if ($tampered =~ /^S\t[^\t]+\t([ACGTN])/m) {
            my $i = $-[1];
            my $base = $1;
            substr($tampered, $i, 1) = $base eq 'A' ? 'C' : 'A';
        }
        else {
            die 'no GFA sequence base to change';
        }
        my $bad = verify_bytes($engine, FH_OP_VERIFY, FH_C_AUTO, $tampered);
        my $bout = $bad->{result} ? fh_result_outcome($bad->{result}) : -1;
        is($bout, FH_OUTCOME_INVALID, 'changed GFA byte outcome invalid');
        record_check(name => 'gfa changed byte: outcome invalid', ok => $bout == FH_OUTCOME_INVALID ? 1 : 0, outcome => $bout);
        my ($brc, $btri) = $bad->{result} ? read_i32(\&fh_result_checksum_matches, $bad->{result}) : (-1, -1);
        is($btri, 0, 'changed GFA byte checksum mismatch');
        record_check(name => 'gfa changed byte: checksum mismatch', ok => $btri == 0 ? 1 : 0, tri => $btri);
        $results{gfa_tampered} = $bad;
    };
}

subtest 'ownership and cleanup' => sub {
    my $ok = 1;
    for my $k (sort keys %results) {
        my $res = $results{$k}{result};
        if ($res) { fh_result_free($res); $results{$k}{result} = 0; } else { $ok = 0; }
    }
    ok($ok, 'every result freed exactly once');
    record_check(name => 'result free success', ok => $ok ? 1 : 0);
    fh_result_free(0);
    fh_error_free(0);
    fh_engine_free(0);
    fh_options_free(0);
    pass('NULL frees are no-ops');
    record_check(name => 'null free no-op', ok => 1);
    fh_engine_free($engine); $engine = 0;
    fh_options_free($opts); $opts = 0;
};

my $ran = Test::More->builder->current_test;
ok($ran > 0, 'non-zero checks executed');
record_check(name => 'non-zero checks executed', ok => $ran > 0 ? 1 : 0, count => $ran);

# Pure accounting: every required name present exactly once and successful,
# at least one check executed, the TAP suite passing, and no skip/todo.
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
