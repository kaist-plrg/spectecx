#include <ebpf_model.p4>
#include <core.p4>

// The STF runner must find the table named hits despite the counter array of that name.

header Test_h {
    bit<8> key;
}

struct Headers_t {
    Test_h test;
}

parser prs(packet_in p, out Headers_t headers) {
    state start {
        p.extract(headers.test);
        transition accept;
    }
}

control pipe(inout Headers_t headers, out bool pass) {
    CounterArray(32w1, false) hits;

    action allow() {
        pass = true;
    }

    @name(".hits")
    table t {
        key = { headers.test.key : exact; }
        actions = {
            allow;
            NoAction;
        }
        implementation = hash_table(32w8);
        const default_action = NoAction;
    }

    apply {
        hits.increment(32w0);
        pass = false;
        t.apply();
    }
}

ebpfFilter(prs(), pipe()) main;
