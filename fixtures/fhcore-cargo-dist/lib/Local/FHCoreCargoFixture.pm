package Local::FHCoreCargoFixture;
use strict;
use warnings;
use 5.026;

# DISPOSABLE PACKAGING QUALIFICATION FIXTURE.
# Not a production module, not a CPAN namespace claim, not G1 completion.

our $VERSION = '0.000001';

use FFI::Platypus 2.00;

my $ffi = FFI::Platypus->new(api => 2);
$ffi->bundle;

$ffi->attach(fh_abi_major => [] => 'uint32');
$ffi->attach(fh_abi_minor => [] => 'uint32');
$ffi->attach(fh_engine_version => ['opaque','opaque'] => 'sint32');
$ffi->attach(fh_options_new => ['opaque'] => 'sint32');
$ffi->attach(fh_options_free => ['opaque'] => 'void');
$ffi->attach(fh_engine_new => ['opaque','opaque','opaque'] => 'sint32');
$ffi->attach(fh_engine_free => ['opaque'] => 'void');
$ffi->attach(fh_error_free  => ['opaque'] => 'void');
$ffi->attach(fh_error_code => ['opaque'] => 'sint32');
$ffi->attach(fh_error_message => ['opaque','opaque','opaque'] => 'sint32');

sub abi_major { fh_abi_major() }
sub abi_minor { fh_abi_minor() }

sub _ptr_buf { pack('Q', 0) }
sub _size_buf { pack('Q', 0) }
sub _buf_ptr { unpack('Q', pack('P', $_[0])) }
sub _deref_ptr { unpack('Q', $_[0]) }
sub _deref_size { unpack('Q', $_[0]) }

sub engine_version {
    my $pp = _ptr_buf(); my $np = _size_buf();
    my $rc = fh_engine_version(_buf_ptr($pp), _buf_ptr($np));
    return { rc => $rc, version => undef } if $rc != 0;
    my $p = _deref_ptr($pp); my $n = _deref_size($np);
    return { rc => $rc, version => '' } if !$p || $n == 0;
    my $tmp = $ffi->cast('opaque' => 'string', $p);
    return { rc => $rc, version => substr($tmp, 0, $n) };
}

sub options_new {
    my $op = _ptr_buf();
    my $rc = fh_options_new(_buf_ptr($op));
    return { rc => $rc, ptr => _deref_ptr($op) };
}
sub options_free { fh_options_free($_[0]||0) }

sub engine_new {
    my ($opts) = @_;
    my $ep = _ptr_buf(); my $errp = _ptr_buf();
    my $rc = fh_engine_new($opts||0, _buf_ptr($ep), _buf_ptr($errp));
    return { rc => $rc, ptr => _deref_ptr($ep), err => _deref_ptr($errp) };
}
sub engine_free { fh_engine_free($_[0]||0) }
sub error_free { fh_error_free($_[0]||0) }
sub error_code { fh_error_code($_[0]||0) }

sub error_message {
    my ($err) = @_;
    my $pp = _ptr_buf(); my $np = _size_buf();
    my $rc = fh_error_message($err||0, _buf_ptr($pp), _buf_ptr($np));
    return { rc => $rc, message => undef } if $rc != 0;
    my $p = _deref_ptr($pp); my $n = _deref_size($np);
    return { rc => $rc, message => '' } if !$p || $n == 0;
    my $tmp = $ffi->cast('opaque' => 'string', $p);
    return { rc => $rc, message => substr($tmp, 0, $n) };
}

# Negative control: pass NULL engine_out pointer to fh_engine_new
sub engine_new_raw_bad {
    my $errp = _ptr_buf();
    my $rc = fh_engine_new(0, 0, _buf_ptr($errp));
    my $err = _deref_ptr($errp);
    fh_error_free($err) if $err;
    return $rc;
}

1;
