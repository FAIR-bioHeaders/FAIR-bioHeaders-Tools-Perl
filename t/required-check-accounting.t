use strict;
use warnings;
use Test::More;

# Required-case accounting controls for scripts/ffi_fasta_verification.pl.
# The accounting sub is extracted so each defect class is exercised with
# synthetic input, independent of a real engine run.

my $script = 'scripts/ffi_fasta_verification.pl';
open my $fh, '<', $script or die "open $script: $!";
my $source = do { local $/; <$fh> };
close $fh;

my ($manifest) = $source =~ /(sub manifest_problems \{.*?\n\})/s;
BAIL_OUT('manifest_problems not found in the probe') unless $manifest;
eval $manifest;
die $@ if $@;

sub problems { return join '; ', manifest_problems(@_) }

my @good = ({ name => 'a', ok => 1 }, { name => 'b', ok => 1 });
my @required = qw(a b);

is(problems(\@good, \@required, [], 2, 1), '', 'well-formed manifest has no problems');

like(problems([{ name => 'a', ok => 1 }], \@required, [], 1, 1),
    qr/missing required check: b/, 'missing required check is rejected');

like(problems([], [], [], 0, 1),
    qr/no checks executed/, 'zero executed checks are rejected');

like(problems(\@good, \@required, [{ type => 'skip', name => 'skipped case' }], 2, 1),
    qr/TAP skip not allowed: skipped case/, 'skipped TAP case is rejected');

like(problems(\@good, \@required, [{ type => 'todo', name => 'todo case' }], 2, 1),
    qr/TAP todo not allowed: todo case/, 'TODO TAP case is rejected');

like(problems([{ name => 'a', ok => 1 }, { name => 'a', ok => 1 }], ['a'], [], 2, 1),
    qr/duplicate check: a/, 'duplicate required check is rejected');

like(problems([{ name => 'a', ok => 0 }], ['a'], [], 1, 1),
    qr/required check not ok: a/, 'failed required check is rejected');

like(problems(\@good, \@required, [], 2, 0),
    qr/TAP suite is not passing/, 'all checks ok but failing TAP suite is rejected');

done_testing();
