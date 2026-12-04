use warnings;
use strict;

use Carp qw(carp confess cluck);
use Data::Dumper;
use Test::More;

no warnings "experimental::signatures";
use feature qw(signatures);

use lib 't/lib';
use Test::Ravada;


###############################################################################

sub test_deny_reqs() {

    my $user = create_user();
    my $args = { uid => $user->id};

    for my $command ( qw(

                change_owner
                check_storage
                cleanup
                cmd_cleanup
                connect_node
                copy_screenshot
                discover
                domain_autostart
                list_unused_volumes
                manage_pools
                move_volume
                rebase
                refresh_vms
                refresh_storage
                remove_files
                remove_clones
                shutdown_node
                start_clones
                start_node
                spinoff
                update_iso_urls
                )
    ) {
        my $req = Ravada::Request->_new_request(
                command => $command
            , args => {}
        );
        wait_request(request => $req, check_error => 0);
        is ($req->status(),'done');
        like ($req->error(),qr/missing user id/);

        $req = Ravada::Request->_new_request(
                command => $command
            , args => $args
        );
        wait_request(request => $req, check_error => 0);
        is ($req->status(),'done');

        like ($req->error(),qr/not authorized/);
    }
}

###############################################################################

init();

test_deny_reqs();

end();
done_testing();
