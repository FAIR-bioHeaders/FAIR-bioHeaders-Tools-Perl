use strict;
use warnings;
use ExtUtils::MakeMaker;
use FFI::Build::MM;

# DISPOSABLE PACKAGING QUALIFICATION FIXTURE.
# Not a production module, not a CPAN namespace claim, not G1 completion.

my $fbmm = FFI::Build::MM->new;

WriteMakefile($fbmm->mm_args(
    ABSTRACT       => 'Disposable FFI::Build::File::Cargo qualification fixture (NOT production)',
    DISTNAME       => 'Local-FHCoreCargoFixture',
    NAME           => 'Local::FHCoreCargoFixture',
    VERSION_FROM   => 'lib/Local/FHCoreCargoFixture.pm',
    CONFIGURE_REQUIRES => {
        'ExtUtils::MakeMaker'     => '6.64',
        'FFI::Build::MM'          => '1.00',
        'FFI::Build::File::Cargo' => '0.17',
    },
    BUILD_REQUIRES => {
        'FFI::Build::MM'          => '1.00',
        'FFI::Build::File::Cargo' => '0.17',
    },
    PREREQ_PM => {
        'FFI::Platypus' => '2.00',
    },
    TEST_REQUIRES => {
        'Test::More' => '0.98',
    },
));

sub MY::postamble {
    $fbmm->mm_postamble;
}
