use warnings;
use strict;

use Carp qw( croak confess );
use Data::Dumper;
use HTML::Lint;
use Test::More;
use Test::Mojo;
use Mojo::File 'path';
use Mojo::JSON qw(decode_json);

use lib 't/lib';
use Test::Ravada;

no warnings "experimental::signatures";
use feature qw(signatures);

my $SECONDS_TIMEOUT = 15;

my $t;

my $URL_LOGOUT = '/logout';
my ($USERNAME, $PASSWORD);
my $SCRIPT = path(__FILE__)->dirname->sibling('../script/rvd_front');

my $BASE_NAME = "zz-test-base-alpine";

################################################################################

sub test_change_owner($vm_name, $base) {

    my $clone = clone($base, user_admin->id);

    my $user_name = new_domain_name();
    my $pass = "$$ $$";
    my $user = Ravada::Auth::SQL->new(name => $user_name);
    $user->remove();
    $user = create_user($user_name, $pass);

    mojo_login($t,$user_name,$pass);
    my $id_req = mojo_request($t,'change_owner',{ id_domain => $clone->id},
        { wait => 1, check_error => 0 });
    my $req = Ravada::Request->open($id_req);
    like($req->error, qr/./);
    diag($req->error);

    my $clone2 = Ravada::Front::Domain->open($clone->id);
    is($clone2->_data('id_owner'), user_admin->id );
    remove_domain_and_clones_req($clone);

    $user->remove();
}

################################################################################

$ENV{MOJO_MODE} = 'development';
init('/etc/ravada.conf',0);
my $connector = rvd_back->connector;
like($connector->{driver} , qr/mysql/i) or BAIL_OUT;

if (!ping_backend()) {
    diag("SKIPPED: no backend");
    done_testing();
    exit;
}
$Test::Ravada::BACKGROUND=1;

$t = Test::Mojo->new($SCRIPT);

clean();
for my $vm_name (@{rvd_front->list_vm_types} ) {
    mojo_login($t, user_admin->name,"$$ $$");
    my $base = mojo_clone_and_base($vm_name, $t);
    test_change_owner($vm_name, $base);
}

remove_old_domains_req(0); # 0=do not wait for them
clean();
end();
remove_old_domains_req(0); # 0=do not wait for them
done_testing();
