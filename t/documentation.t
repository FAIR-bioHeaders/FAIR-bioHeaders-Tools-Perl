use strict;
use warnings;
use Test::More;
use File::Spec;

# Native documentation guard for Tools-Perl. No Python, no network.
# It checks the repository's own documentation files, not external sites.

my @files = qw(AGENTS.md README.md LICENSE);
plan tests => 11;

for my $file (@files) {
    ok(-s $file, "$file exists and is non-empty");
}

sub slurp {
    my ($path) = @_;
    open my $fh, '<', $path or die "open $path: $!";
    local $/;
    return <$fh>;
}

sub relative_links {
    my ($text) = @_;
    my @links;
    my $in_code = 0;
    for my $line (split /\n/, $text) {
        if ($line =~ /^\s*```/) { $in_code = !$in_code; next }
        next if $in_code;
        while ($line =~ /\]\(([^)\s]+)(?:\s+"[^"]*")?\)/g) {
            my $target = $1;
            next if $target =~ m{\A[a-zA-Z][a-zA-Z0-9+.-]*:};    # http, https, mailto
            next if $target =~ /\A#/;                            # same-page anchor
            $target =~ s/#.*\z//;                                # strip fragment
            push @links, $target if length $target;
        }
    }
    return @links;
}

my @missing;
for my $file (qw(AGENTS.md README.md)) {
    my $text = slurp($file);
    push @missing, map { "$file -> $_" } grep { !-e $_ } relative_links($text);
}
is_deeply(\@missing, [], 'every relative Markdown link resolves') or diag(join "\n", @missing);

my $agents = slurp('AGENTS.md');
unlike($agents, qr/^ \+ "\\n"$/m, 'no stray generated text in AGENTS.md');
like($agents, qr/## Shared maintainer authority/, 'shared maintainer authority section is present');
like($agents, qr/7823709888/, 'shared maintainer authority cites the decision');
unlike($agents, qr/only humans merge/, 'no contradictory human-only merge claim');
unlike($agents, qr/Add every issue to the connected Project 9 board/, 'no blanket Project 9 routing');

my $readme = slurp('README.md');
unlike($readme, qr/production-ready|is available on CPAN/i, 'README makes no unsupported production/CPAN claim');

my $fences_ok = 1;
for my $file (qw(AGENTS.md README.md)) {
    my $text = slurp($file);
    my $count = () = $text =~ /^\s*```/mg;
    $fences_ok = 0 if $count % 2;
}
ok($fences_ok, 'code fences are balanced in AGENTS.md and README.md');
