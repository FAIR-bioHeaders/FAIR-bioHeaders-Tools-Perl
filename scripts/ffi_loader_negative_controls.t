#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir tempfile);
use File::Spec;
use JSON::PP;
use Cwd qw(abs_path);
use FindBin qw($Bin);

# Negative controls for ffi_loader_qualification.pl.
# These prove fail-closed behavior for missing/partial/skipped execution.
# Requires: Perl, FFI::Platypus available in PERL5LIB, and an exact libfhcore
# artifact matching expected ABI/engine identity.

my $script = File::Spec->catfile($Bin, 'ffi_loader_qualification.pl');
ok(-f $script, 'qualification script exists');

my $lib = $ENV{FHCORE_LIB};
my $abi_major = $ENV{FHCORE_ABI_MAJOR} // '0';
my $abi_minor = $ENV{FHCORE_ABI_MINOR} // '3';
my $engine = $ENV{FHCORE_ENGINE_VERSION} // '0.2.0';

if (!$lib || !-f $lib) {
    plan skip_all => 'FHCORE_LIB not set to an existing libfhcore artifact; negative controls requiring artifact are NOT_RUN';
}

$lib = abs_path($lib);
my $perl5lib = $ENV{PERL5LIB} // '';

sub run_qual {
    my (%args) = @_;
    my $dir = tempdir(CLEANUP => 1);
    my $receipt = File::Spec->catfile($dir, 'receipt.json');
    my @cmd = ('perl', $args{script} // $script,
        '--lib', $args{lib} // $lib,
        '--expect-abi-major', $args{abi_major} // $abi_major,
        '--expect-abi-minor', $args{abi_minor} // $abi_minor,
        '--expect-engine', $args{engine} // $engine,
        '--receipt', $args{receipt} // $receipt,
    );
    my $out = File::Spec->catfile($dir, 'out.txt');
    my $cmd = join ' ', map { my $q=$_; $q =~ s/'/'\\''/g; "'$q'" } @cmd;
    my $full = "PERL5LIB=" . _sh($perl5lib) . " $cmd > " . _sh($out) . " 2>&1";
    my $rc = system('/bin/sh', '-c', $full);
    my $exit = $rc == -1 ? -1 : ($rc >> 8);
    my $text = '';
    if (open my $fh, '<:raw', $out) { local $/; $text = <$fh>; close $fh; }
    my $json;
    my $rpath = $args{receipt} // $receipt;
    if (-f $rpath) {
        if (open my $fh, '<:raw', $rpath) { local $/; my $j=<$fh>; close $fh; eval { $json = decode_json($j) }; }
    }
    return { exit => $exit, text => $text, receipt => $json, receipt_path => $rpath };
}

sub _sh { my $s=shift; $s =~ s/'/'\\''/g; return "'$s'" }

sub slurp { open my $fh, '<:raw', $_[0] or die $!; local $/; my $s=<$fh>; close $fh; $s }

sub write_file { open my $fh, '>:raw', $_[0] or die $!; print $fh $_[1] or die $!; close $fh or die $! }

# Baseline happy path
subtest 'baseline happy path' => sub {
    my $r = run_qual();
    is($r->{exit}, 0, 'happy path exits 0');
    is($r->{receipt}{status}, 'PASS', 'happy path receipt PASS');
    ok($r->{receipt}{tests}{required_checks_ok}, 'required checks ok');
};

# Reproduced lifecycle skip_all injection
subtest 'injected lifecycle skip_all fails closed' => sub {
    my $dir = tempdir(CLEANUP => 1);
    my $copy = File::Spec->catfile($dir, 'qual.pl');
    my $src = slurp($script);
    my $needle = "subtest 'lifecycle and cleanup smoke' => sub {";
    my $inject = $needle . "\n    plan skip_all => \"review injected missing prerequisite\";";
    ok(index($src, $needle) >= 0, 'found lifecycle subtest');
    $src =~ s/\Q$needle\E/$inject/ or die 'inject failed';
    write_file($copy, $src);
    my $r = run_qual(script => $copy);
    isnt($r->{exit}, 0, 'skip_all injection exits nonzero');
    is($r->{receipt}{status}, 'FAIL', 'receipt FAIL');
    ok(!$r->{receipt}{tests}{required_checks_ok}, 'required checks not ok');
    my $problems = join("\n", @{$r->{receipt}{required_check_failures} // []});
    like($problems, qr/TAP skip not allowed|missing required check/, 'failure reports skip/missing');
};

# Missing required check (remove a record_check by injection)
subtest 'missing required check fails closed' => sub {
    my $dir = tempdir(CLEANUP => 1);
    my $copy = File::Spec->catfile($dir, 'qual.pl');
    my $src = slurp($script);
    # remove engine_free success record_check
    my $needle = "record_check(name => 'engine_free success', ok => 1);";
    ok(index($src, $needle) >= 0, 'found engine_free success record');
    $src =~ s/\Q$needle\E/# removed for negative control/ or die 'remove failed';
    write_file($copy, $src);
    my $r = run_qual(script => $copy);
    isnt($r->{exit}, 0, 'missing check exits nonzero');
    is($r->{receipt}{status}, 'FAIL', 'receipt FAIL');
    my $problems = join("\n", @{$r->{receipt}{required_check_failures} // []});
    like($problems, qr/missing required check: engine_free success/, 'reports missing check');
};

# ABI mismatch preserves refusal
subtest 'ABI mismatch fails closed' => sub {
    my $r = run_qual(abi_minor => '999');
    isnt($r->{exit}, 0, 'ABI mismatch exits nonzero');
    is($r->{receipt}{status}, 'FAIL', 'receipt FAIL');
};

# Engine version mismatch preserves refusal
subtest 'engine version mismatch fails closed' => sub {
    my $r = run_qual(engine => '9.9.9-mismatch');
    isnt($r->{exit}, 0, 'engine mismatch exits nonzero');
    is($r->{receipt}{status}, 'FAIL', 'receipt FAIL');
};

# Unwritable receipt
subtest 'unwritable receipt fails closed' => sub {
    my $dir = tempdir(CLEANUP => 1);
    my $bad = File::Spec->catfile($dir, 'no', 'such', 'receipt.json');
    my $r = run_qual(receipt => $bad);
    isnt($r->{exit}, 0, 'unwritable receipt exits nonzero');
    like($r->{text}, qr/receipt write failed|cannot write receipt/, 'reports receipt write failure');
};

# Duplicate required check
subtest 'duplicate required check fails closed' => sub {
    my $dir = tempdir(CLEANUP => 1);
    my $copy = File::Spec->catfile($dir, 'qual.pl');
    my $src = slurp($script);
    my $needle = "record_check(name => 'engine_free success', ok => 1);";
    ok(index($src, $needle) >= 0, 'found target record');
    my $dup = $needle . "\n    " . $needle;
    $src =~ s/\Q$needle\E/$dup/ or die 'dup failed';
    write_file($copy, $src);
    my $r = run_qual(script => $copy);
    isnt($r->{exit}, 0, 'duplicate check exits nonzero');
    is($r->{receipt}{status}, 'FAIL', 'receipt FAIL');
    my $problems = join("\n", @{$r->{receipt}{required_check_failures} // []});
    like($problems, qr/duplicate check|duplicate required check name/, 'reports duplicate');
};

done_testing();
