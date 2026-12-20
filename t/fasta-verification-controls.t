use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use JSON::PP;
use Digest::SHA qw(sha256_hex);

# Controls for scripts/ffi_fasta_verification.pl.
# Native Perl only. The engine-backed cases need FHCORE_LIB (and FHCORE_FIXTURE);
# CI sets FHCORE_REQUIRE_FASTA_VERIFICATION=1 so a missing library fails instead
# of skipping. This is a bounded qualification, not a production binding test.

my $script = 'scripts/ffi_fasta_verification.pl';
my $perl = $^X;
open my $probe_fh, '<', $script or die "open $script: $!";
my $probe_source = do { local $/; <$probe_fh> };
close $probe_fh;
my ($stream_step_sub) = $probe_source =~ /(sub stream_step_ok \{.*?\n\})/s;
die 'stream_step_ok not found' unless $stream_step_sub;
eval $stream_step_sub;
die $@ if $@;

my @identity = (
    '--expect-abi-major', defined $ENV{FHCORE_EXPECT_ABI_MAJOR} ? $ENV{FHCORE_EXPECT_ABI_MAJOR} : 0,
    '--expect-abi-minor', defined $ENV{FHCORE_EXPECT_ABI_MINOR} ? $ENV{FHCORE_EXPECT_ABI_MINOR} : 6,
    '--expect-engine', defined $ENV{FHCORE_EXPECT_ENGINE} ? $ENV{FHCORE_EXPECT_ENGINE} : '0.6.0',
);

# Classify a raw wait status: a normal exit, a signal, or a wait error.
# A signal-only status must never collapse to exit 0 via ">> 8".
sub classify_wait_status {
    my ($raw, $err) = @_;
    return { kind => 'wait-error', detail => defined $err ? "$err" : 'unknown' }
        if !defined $raw || $raw == -1;
    my $signal = $raw & 127;
    return { kind => 'signal', signal => $signal, core => ($raw & 128) ? 1 : 0 } if $signal;
    return { kind => 'exit', code => $raw >> 8 };
}

sub status_label {
    my ($s) = @_;
    return "wait-error:$s->{detail}" if $s->{kind} eq 'wait-error';
    return "signal:$s->{signal}" . ($s->{core} ? ':core' : '') if $s->{kind} eq 'signal';
    return "exit:$s->{code}";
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
    my $st = classify_wait_status($raw, $!);
    return ($st, defined $out ? $out : '');
}

sub run_probe { run_cmd($perl, $script, @_) }

sub is_exit_nonzero {
    my ($st, $label) = @_;
    is($st->{kind}, 'exit', "$label: normal exit status");
    isnt($st->{code}, 0, "$label: nonzero exit");
}

# Stream-control controls: a failed step or a missing handle cannot be accepted.
ok(stream_step_ok(0, 1, 0), 'successful stream step is accepted');
ok(!stream_step_ok(1, 1, 0), 'failed construction/feed/finish rc is rejected');
ok(!stream_step_ok(0, 0, 0), 'missing stream handle or result is rejected');
ok(!stream_step_ok(0, 1, 1), 'error handle is rejected');
like($probe_source, qr/'streaming: new succeeds'/, 'stream construction is a required check');
like($probe_source, qr/'streaming: feed succeeds'/, 'stream feed is a required check');
like($probe_source, qr/'streaming: finish succeeds'/, 'stream completion is a required check');

# Status-classification controls: crashes and wait errors cannot look like success.
is(status_label(classify_wait_status(0)), 'exit:0', 'success status is exit 0');
is(status_label(classify_wait_status(7 << 8)), 'exit:7', 'normal failure is exit 7');
is(status_label(classify_wait_status(15)), 'signal:15', 'signal-only status is not exit 0');
is(status_label(classify_wait_status(139)), 'signal:11:core', 'segfault status is signal 11 with core');
like(status_label(classify_wait_status(-1, 'No child processes')), qr/^wait-error:/, 'wait error is distinct');

my ($st, $out) = run_cmd($perl, '-e', 'kill 15, $$');
is($st->{kind}, 'signal', 'crashed child is classified as signal');
is($st->{signal}, 15, 'SIGTERM is reported');
isnt(status_label($st), 'exit:0', 'crashed child cannot pass as exit 0');

($st, $out) = run_cmd($perl, '-e', 'print "unrelated failure\n"; exit 7');
is(status_label($st), 'exit:7', 'unrelated failure keeps its status');
unlike($out, qr/candidate (ABI|engine) does not match expected identity/, 'unrelated failure does not match a refusal reason');

($st, $out) = run_probe();
is_exit_nonzero($st, 'missing --lib');
like($out, qr/missing required --lib/, 'missing --lib is reported');

($st, $out) = run_probe('--lib', '/no/such/libfhcore.so', '--fixture', 'AGENTS.md', @identity);
is_exit_nonzero($st, 'nonexistent library');
like($out, qr/path does not resolve|not a regular file/, 'nonexistent library is refused by discovery');

if (!$ENV{FHCORE_LIB}) {
    if ($ENV{FHCORE_REQUIRE_FASTA_VERIFICATION}) {
        fail('FHCORE_REQUIRE_FASTA_VERIFICATION is set but FHCORE_LIB is missing');
    }
    else {
        SKIP: { skip 'set FHCORE_LIB (and FHCORE_FIXTURE) to run engine-backed controls', 13 }
    }
    done_testing();
    exit 0;
}

my $fixture = $ENV{FHCORE_FIXTURE} or fail('FHCORE_FIXTURE is required with FHCORE_LIB');
my $tmp = tempdir(CLEANUP => 1);
my $receipt = $ENV{FHCORE_RECEIPT} || "$tmp/receipt.json";
my @gfa = $ENV{FHCORE_GFA_FIXTURE} ? ('--gfa-fixture', $ENV{FHCORE_GFA_FIXTURE}) : ();

($st, $out) = run_probe('--lib', $ENV{FHCORE_LIB}, '--fixture', $fixture, @gfa, @identity, '--receipt', $receipt);
is($st->{kind}, 'exit', 'fixture verification: normal exit');
is($st->{code}, 0, 'accepted ABI fixture verification exits 0') or diag($out);
ok(-s $receipt, 'receipt written');
if (-s $receipt) {
    open my $fh, '<', $receipt or die "$receipt: $!";
    local $/;
    my $r = JSON::PP->new->decode(<$fh>);
    close $fh;
    is($r->{status}, 'PASS', 'receipt status PASS');
    is($r->{tests}{required_checks_ok}, 1, 'required checks satisfied');
    is($r->{artifact}{sha256}, file_sha256($ENV{FHCORE_LIB}), 'receipt records the tested library hash');
    is($r->{fixture}{sha256}, file_sha256($fixture), 'receipt records the tested fixture hash');
    if ($ENV{FHCORE_GFA_FIXTURE}) {
        is($r->{gfa_fixture}{sha256}, file_sha256($ENV{FHCORE_GFA_FIXTURE}), 'receipt records the tested GFA fixture hash');
    }
}

($st, $out) = run_probe('--lib', $ENV{FHCORE_LIB}, '--fixture', $fixture,
    '--expect-abi-major', $identity[1], '--expect-abi-minor', 99, '--expect-engine', $identity[5]);
is_exit_nonzero($st, 'wrong ABI identity');
like($out, qr/Bail out!\s+candidate ABI does not match expected identity/, 'wrong ABI gives the intended refusal reason');

($st, $out) = run_probe('--lib', $ENV{FHCORE_LIB}, '--fixture', $fixture,
    '--expect-abi-major', $identity[1], '--expect-abi-minor', $identity[3], '--expect-engine', '0.0.0');
is_exit_nonzero($st, 'wrong engine identity');
like($out, qr/Bail out!\s+candidate engine does not match expected identity/, 'wrong engine gives the intended refusal reason');

done_testing();

sub file_sha256 {
    my ($path) = @_;
    open my $fh, '<:raw', $path or die "cannot read $path: $!";
    my $sha = Digest::SHA->new(256);
    $sha->addfile($fh);
    close $fh;
    return $sha->hexdigest;
}
