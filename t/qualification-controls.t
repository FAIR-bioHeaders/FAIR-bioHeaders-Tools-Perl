use strict;
use warnings;
use Test::More;
use JSON::PP;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use Cwd qw(abs_path);
open my $fh, '<', 'scripts/ffi_cargo_dist_qualification.pl' or die $!;
my $source = do { local $/; <$fh> };
my ($runner) = $source =~ /(sub run_cmd \{.*?\n\})/s;
eval $runner; die $@ if $@;
local $ENV{CARGO_TARGET_DIR} = '/inherited-target-must-not-leak';
is(run_cmd(cmd=>[$^X, '-e', 'exit exists($ENV{CARGO_TARGET_DIR}) ? 1 : 0']), 0, 'inherited target removed');
is(run_cmd(cmd=>[$^X, '-e', 'exit $ENV{CARGO_TARGET_DIR} eq "explicit" ? 0 : 1'], env=>{CARGO_TARGET_DIR=>'explicit'}), 0, 'explicit target retained');
is(run_cmd(cmd=>[$^X, '-e', 'kill 9, $$']), 137, 'signal termination is failure');
my ($installed_test) = $source =~ /my \$test_code = <<'PL';\n(.*?)\nPL\n/s;
my $dir = tempdir(CLEANUP=>1);
make_path("$dir/Local");
open my $module, '>', "$dir/Local/FHCoreCargoFixture.pm" or die $!;
print $module <<'MODULE';
package Local::FHCoreCargoFixture;
sub abi_major { 0 }
sub abi_minor { 3 }
sub engine_version { die "UNSAFE engine call\n" if $ENV{EXP_ABI_MAJOR} != 0; return {rc=>0,version=>'0.3.0'} }
sub options_new { die "UNSAFE allocation\n" }
1;
MODULE
close $module;
open my $test, '>', "$dir/test.pl" or die $!; print $test $installed_test; close $test;
for my $case ([999,'0.3.0','ABI mismatch'], [0,'wrong','engine mismatch']) {
 my $log="$dir/log";
 my $rc=run_cmd(cmd=>[$^X,"$dir/test.pl"],env=>{PERL5LIB=>$dir,EXP_ABI_MAJOR=>$case->[0],EXP_ABI_MINOR=>3,EXP_ENGINE=>$case->[1]},log=>$log);
 open my $lf,'<',$log or die $!; my $text=do{local $/;<$lf>};
 isnt($rc,0,"$case->[2] fails"); like($text,qr/\Q$case->[2]\E/, 'explicit mismatch bailout'); unlike($text,qr/UNSAFE/,'no subsequent native operation');
}
my $receipt = { checks => [] };
my ($checker) = $source =~ /(sub check \{.*?\n\})/s;
eval $checker; die $@ if $@;
check(name=>'positive',ok=>1);
check(name=>'negative',ok=>0);
my $decoded = decode_json(encode_json($receipt));
ok(JSON::PP::is_bool($decoded->{checks}[0]{ok}) && $decoded->{checks}[0]{ok}, 'success encodes as JSON true');
ok(JSON::PP::is_bool($decoded->{checks}[1]{ok}) && !$decoded->{checks}[1]{ok}, 'failure encodes as JSON false');
done_testing;
