use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use JSON::PP;

# Controls for scripts/ffi_installed_verify_qualification.pl.
# Native Perl only. The installed-distribution run needs FHCORE_LIB and
# FHCORE_FIXTURE; CI sets FHCORE_REQUIRE_INSTALLED_VERIFY=1 so a missing
# library fails instead of skipping. Bounded qualification, not production.

my $script = 'scripts/ffi_installed_verify_qualification.pl';
my $perl = $^X;
my @identity = (
    '--expect-abi-major', defined $ENV{FHCORE_EXPECT_ABI_MAJOR} ? $ENV{FHCORE_EXPECT_ABI_MAJOR} : 0,
    '--expect-abi-minor', defined $ENV{FHCORE_EXPECT_ABI_MINOR} ? $ENV{FHCORE_EXPECT_ABI_MINOR} : 6,
    '--expect-engine', defined $ENV{FHCORE_EXPECT_ENGINE} ? $ENV{FHCORE_EXPECT_ENGINE} : '0.6.0',
);

sub classify_wait_status {
    my ($raw, $err) = @_;
    return { kind => 'wait-error', detail => defined $err ? "$err" : 'unknown' }
        if !defined $raw || $raw == -1;
    my $signal = $raw & 127;
    return { kind => 'signal', signal => $signal, core => ($raw & 128) ? 1 : 0 } if $signal;
    return { kind => 'exit', code => $raw >> 8 };
}

sub run_cmd {
    my (@cmd) = @_;
    my $pid = open(my $fh, '-|');
    die "fork: $!" unless defined $pid;
    if (!$pid) {
        open STDERR, '>&', \*STDOUT or die "dup: $!";
        exec @cmd;
        exit 127;
    }
    local $/;
    my $out = <$fh>;
    close $fh;
    my $raw = $?;
    return (classify_wait_status($raw, $!), defined $out ? $out : '');
}

sub run_script { return run_cmd($perl, $script, @_) }

my ($st, $out) = run_script();
is($st->{kind}, 'exit', 'missing args: normal exit');
isnt($st->{code}, 0, 'missing args: nonzero');
like($out, qr/missing required --lib/, 'missing --lib is reported');

($st, $out) = run_script('--lib', '/no/such/libfhcore.so', '--fixture', 'AGENTS.md', @identity);
is($st->{kind}, 'exit', 'nonexistent library: normal exit');
isnt($st->{code}, 0, 'nonexistent library: nonzero');
like($out, qr/path does not resolve|not a regular file/, 'nonexistent library is refused by discovery');

if (!$ENV{FHCORE_LIB}) {
    if ($ENV{FHCORE_REQUIRE_INSTALLED_VERIFY}) {
        fail('FHCORE_REQUIRE_INSTALLED_VERIFY is set but FHCORE_LIB is missing');
    }
    else {
        SKIP: { skip 'set FHCORE_LIB (and FHCORE_FIXTURE) to run the installed-distribution control', 4 }
    }
    done_testing();
    exit 0;
}

my $fixture = $ENV{FHCORE_FIXTURE} or fail('FHCORE_FIXTURE is required with FHCORE_LIB');
my $tmp = tempdir(CLEANUP => 1);
my $receipt = "$tmp/receipt.json";
my @gfa = $ENV{FHCORE_GFA_FIXTURE} ? ('--gfa-fixture', $ENV{FHCORE_GFA_FIXTURE}) : ();

($st, $out) = run_script('--lib', $ENV{FHCORE_LIB}, '--fixture', $fixture, @identity,
    @gfa, '--receipt', $receipt);
is($st->{kind}, 'exit', 'installed qualification: normal exit');
is($st->{code}, 0, 'installed qualification exits 0') or diag($out);
ok(-s $receipt, 'receipt written');
if (-s $receipt) {
    open my $fh, '<', $receipt or die "$receipt: $!";
    local $/;
    my $r = JSON::PP->new->decode(<$fh>);
    close $fh;
    is($r->{status}, 'PASS', 'receipt status PASS');
    is($r->{tests}{required_checks_ok}, 1, 'required checks satisfied');
}

($st, $out) = run_script('--lib', $ENV{FHCORE_LIB}, '--fixture', $fixture,
    '--expect-abi-major', $identity[1], '--expect-abi-minor', 99, '--expect-engine', $identity[5]);
is($st->{kind}, 'exit', 'wrong ABI: normal exit');
isnt($st->{code}, 0, 'wrong ABI: nonzero');

done_testing();
