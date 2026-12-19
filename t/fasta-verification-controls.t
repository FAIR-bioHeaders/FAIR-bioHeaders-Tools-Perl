use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use JSON::PP;

# Controls for scripts/ffi_fasta_verification.pl.
# Native Perl only. The engine-backed cases need FHCORE_LIB (and FHCORE_FIXTURE);
# CI sets FHCORE_REQUIRE_FASTA_VERIFICATION=1 so a missing library fails instead
# of skipping. This is a bounded qualification, not a production binding test.

my $script = 'scripts/ffi_fasta_verification.pl';
my $perl = $^X;
my @identity = (
    '--expect-abi-major', defined $ENV{FHCORE_EXPECT_ABI_MAJOR} ? $ENV{FHCORE_EXPECT_ABI_MAJOR} : 0,
    '--expect-abi-minor', defined $ENV{FHCORE_EXPECT_ABI_MINOR} ? $ENV{FHCORE_EXPECT_ABI_MINOR} : 6,
    '--expect-engine', defined $ENV{FHCORE_EXPECT_ENGINE} ? $ENV{FHCORE_EXPECT_ENGINE} : '0.6.0',
);

sub run_probe {
    my (@args) = @_;
    my $pid = open(my $fh, '-|');
    die "fork: $!" unless defined $pid;
    if (!$pid) {
        open STDERR, '>&', \*STDOUT or die "dup: $!";
        exec $perl, $script, @args;
        exit 127;
    }
    local $/;
    my $out = <$fh>;
    close $fh;
    my $rc = $? >> 8;
    return ($rc, defined $out ? $out : '');
}

my ($rc, $out) = run_probe();
isnt($rc, 0, 'missing --lib exits nonzero');
like($out, qr/missing required --lib/, 'missing --lib is reported');

($rc, $out) = run_probe('--lib', '/no/such/libfhcore.so', '--fixture', 'AGENTS.md', @identity);
isnt($rc, 0, 'nonexistent library exits nonzero');
like($out, qr/path does not resolve|not a regular file/, 'nonexistent library is refused by discovery');

if (!$ENV{FHCORE_LIB}) {
    if ($ENV{FHCORE_REQUIRE_FASTA_VERIFICATION}) {
        fail('FHCORE_REQUIRE_FASTA_VERIFICATION is set but FHCORE_LIB is missing');
    }
    else {
        SKIP: { skip 'set FHCORE_LIB (and FHCORE_FIXTURE) to run engine-backed controls', 3 }
    }
    done_testing();
    exit 0;
}

my $fixture = $ENV{FHCORE_FIXTURE} or fail('FHCORE_FIXTURE is required with FHCORE_LIB');
my $tmp = tempdir(CLEANUP => 1);
my $receipt = "$tmp/receipt.json";

($rc, $out) = run_probe('--lib', $ENV{FHCORE_LIB}, '--fixture', $fixture, @identity, '--receipt', $receipt);
is($rc, 0, 'accepted ABI fixture verification exits 0') or diag($out);
ok(-s $receipt, 'receipt written');
if (-s $receipt) {
    open my $fh, '<', $receipt or die "$receipt: $!";
    local $/;
    my $r = JSON::PP->new->decode(<$fh>);
    close $fh;
    is($r->{status}, 'PASS', 'receipt status PASS');
    is($r->{tests}{required_checks_ok}, 1, 'required checks satisfied');
}

($rc, $out) = run_probe('--lib', $ENV{FHCORE_LIB}, '--fixture', $fixture,
    '--expect-abi-major', $identity[1], '--expect-abi-minor', 99, '--expect-engine', $identity[5]);
isnt($rc, 0, 'wrong ABI identity exits nonzero');
like($out, qr/ABI does not match|abi minor/, 'wrong ABI is reported');

($rc, $out) = run_probe('--lib', $ENV{FHCORE_LIB}, '--fixture', $fixture,
    '--expect-abi-major', $identity[1], '--expect-abi-minor', $identity[3], '--expect-engine', '0.0.0');
isnt($rc, 0, 'wrong engine identity exits nonzero');
like($out, qr/engine does not match|engine version/, 'wrong engine is reported');

done_testing();
