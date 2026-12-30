use warnings;
use strict;

use Carp qw(confess);
use Data::Dumper;
use Test::More;

use lib 't/lib';
use Test::Ravada;

no warnings "experimental::signatures";
use feature qw(signatures);

init();
clean();

####################################################################

sub test_queue_removed($vm) {
    my $domain = create_domain($vm);

    $domain->add_volume( format => 'qcow2', size => 1*1024*1024);
    my $req = Ravada::Request->prepare_base(
        uid => user_admin->id
        ,id_domain => $domain->id
    );
    rvd_back->_process_requests_dont_fork();

    is($req->error,'');
    is($req->status(),'done');
    my $req_post;
    my @req = $domain->list_requests();
    for my $req (@req) {
        if ($req->command eq 'post_prepare_base') {
            $req_post = $req;
        }
        next unless ($req->command eq 'wait_job');
        $req->_delete();
    }

    rvd_back->_process_requests_dont_fork(0);
    is ($req_post->status(),'done') if $req_post;

    remove_domain($domain);

    wait_request(debug=>0);
}

sub _new_req_download($vm, $id_iso) {

    my $req = Ravada::Request->download(
        uid => user_admin->id
        ,id_vm => $vm->id
        ,test => 1
        ,id_iso => $id_iso
    );

}

sub test_queue_duplicate($vm) {
    my $n=1;
    my $req = _new_req_download($vm, $n++);
    my $req2 = _new_req_download($vm, $n++);
    my $req3 = _new_req_download($vm, $n++);
    $req->_data('after_request' => $req2->id);
    $req->_data('after_request' => $req3->id);
    $req->_data('after_request' => $req2->id);

    is_deeply($req->_data('after_request'),[$req2->id,$req3->id])
        or die Dumper($req->_data('after_request'));

    my $req1b = Ravada::Request->download(
        uid => user_admin->id
        ,id_vm => $vm->id
        ,test => 1
        ,id_iso => 1
    );
    is($req1b->id,$req->id,$req->command) or exit;

    $req->status('waiting');
    my $req1c = Ravada::Request->download(
        uid => user_admin->id
        ,id_vm => $vm->id
        ,test => 1
        ,id_iso => 1
    );
    is($req1c->id,$req->id,$req->command) or exit;
    $req->_delete();
}

sub test_queue_cycle($vm) {
    my $req = Ravada::Request->download(
        uid => user_admin->id
        ,id_vm => $vm->id
        ,test => 1
        ,id_iso => 1
    );

    my $req2 = Ravada::Request->download(
        uid => user_admin->id
        ,id_vm => $vm->id
        ,test => 1
        ,id_iso => 2
    );
    $req2->_data('after_request' => $req->id);

    is ($req->_deep_recursion($req2->id),1);

    eval {
        $req->_data('after_request' => $req2->id);
    };
    like(''.$@ , qr/deep recursion/);

    my $req3 = Ravada::Request->download(
        uid => user_admin->id
        ,id_vm => $vm->id
        ,test => 1
        ,id_iso => 3
    );

    $req3->_data('after_request' => $req2->id);

    is ($req->_deep_recursion($req3->id),1);

    $req->_delete();
    $req2->_delete();
    $req3->_delete();

}

sub test_queue_cycle3($vm) {
    my $req = Ravada::Request->download(
        uid => user_admin->id
        ,id_vm => $vm->id
        ,test => 1
        ,id_iso => 1
    );

    my $req2 = Ravada::Request->download(
        uid => user_admin->id
        ,id_vm => $vm->id
        ,test => 1
        ,id_iso => 2
    );
    $req2->_data('after_request' => $req->id);

    my $req3 = Ravada::Request->download(
        uid => user_admin->id
        ,id_vm => $vm->id
        ,test => 1
        ,id_iso => 3
    );
    $req3->_data('after_request' => $req2->id);

    is ($req->_deep_recursion($req3->id),1);

    eval {
        $req->_data('after_request' => $req3->id);
    };
    like(''.$@ , qr/deep recursion/);

    $req->_delete();
    $req2->_delete();
    $req3->_delete();

}


####################################################################

init();
clean();

for my $vm_name ( vm_names() ) {

    SKIP: {
        my $vm = rvd_back->search_vm($vm_name);

        my $msg = "SKIPPED test: No $vm_name VM found ";
        if ($vm && $vm_name eq 'KVM' && $>) {
              $msg = "SKIPPED: Test must run as root";
              $vm = undef;
        }

        diag($msg)      if !$vm;
        skip $msg,10    if !$vm;

        diag("test $vm_name");

        # TODO
        # test_queue_remote($vm) if !$<;
        test_queue_cycle($vm);
        test_queue_cycle3($vm);
        test_queue_duplicate($vm);
        test_queue_removed($vm);
    }
}

end();
done_testing();
