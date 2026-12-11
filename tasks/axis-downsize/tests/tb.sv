module tb;
    localparam INPUTS = 600;
    reg clk=0, reset=1;
    reg [63:0] s_tdata=0;
    reg [7:0] s_tkeep=0;
    reg s_tlast=0, s_tvalid=0, m_tready=0;
    wire s_tready, m_tvalid, m_tlast;
    wire [31:0] m_tdata;
    wire [3:0] m_tkeep;
    axis_downsize dut(.*);
    always #5 clk=~clk;

    reg [31:0] expected_data [0:2*INPUTS-1];
    reg [3:0] expected_keep [0:2*INPUTS-1];
    reg expected_last [0:2*INPUTS-1];
    integer head=0, tail=0, accepted=0, seed=32'h5ab0a5e3;
    integer sent=0, cycles=0, idle_cycles=0, drain_cycles=0, byte_index;
    reg stalled=0;
    reg [36:0] stalled_payload;
    reg input_fired;

    task enqueue(input [31:0] data, input [3:0] keep, input last);
        begin
            expected_data[tail]=data;
            expected_keep[tail]=keep;
            expected_last[tail]=last;
            tail=tail+1;
        end
    endtask

    always @(posedge clk) begin
        input_fired = !reset && s_tvalid && s_tready;
        if (reset) begin
            head=0;
            tail=0;
            stalled=0;
        end else begin
            if (input_fired) begin
                accepted=accepted+1;
                if (s_tkeep[3:0] != 0)
                    enqueue(s_tdata[31:0], s_tkeep[3:0], s_tlast && s_tkeep[7:4]==0);
                if (s_tkeep[7:4] != 0)
                    enqueue(s_tdata[63:32], s_tkeep[7:4], s_tlast);
                if (s_tkeep==0 && s_tlast)
                    enqueue(32'd0, 4'd0, 1'b1);
            end
            if (stalled && ((m_tvalid !== 1'b1) ||
                ({m_tdata,m_tkeep,m_tlast} !== stalled_payload)))
                $fatal(1, "output changed during stall");
            if (m_tvalid === 1'b1) begin
                if (head>=tail || m_tkeep !== expected_keep[head] ||
                    m_tlast !== expected_last[head])
                    $fatal(1, "unexpected beat %0d (keep=%h last=%b)",head,m_tkeep,m_tlast);
                for (byte_index=0;byte_index<4;byte_index=byte_index+1)
                    if (m_tkeep[byte_index] &&
                        m_tdata[byte_index*8+:8] !== expected_data[head][byte_index*8+:8])
                        $fatal(1, "wrong valid byte on beat %0d",head);
                if (m_tready)
                    head=head+1;
            end
            stalled=m_tvalid && !m_tready;
            stalled_payload={m_tdata,m_tkeep,m_tlast};
        end
    end

    initial begin
        // Discard a partially sent packet on reset.
        @(negedge clk); reset=0; s_tvalid=1; s_tkeep='1; s_tlast=1;
        s_tdata=64'h67452301_89abcdef;
        @(negedge clk);
        while (!input_fired) @(negedge clk);
        s_tvalid=0;
        m_tready=1;
        @(negedge clk);
        while (head==0) @(negedge clk);
        m_tready=0;
        reset=1;
        @(negedge clk);
        if (m_tvalid !== 1'b0) $fatal(1,"reset left valid asserted");
        reset=0;

        // Exhaust all keep masks with both possible last values.
        // Then exercise random masks and flags with a different ready pattern.
        while (sent<INPUTS || head<tail || idle_cycles<10) begin
            if (!s_tvalid || input_fired) begin
                s_tvalid=sent<INPUTS;
                if (sent<INPUTS) begin
                    s_tdata={$random(seed),$random(seed)};
                    s_tkeep=sent<512 ? sent[7:0] : $random(seed);
                    s_tlast=sent<512 ? sent[8] : ($random(seed)&1);
                    sent=sent+1;
                end
            end
            m_tready=(sent==INPUTS) || ((cycles%23)<14 && ($random(seed)&3)!=0);
            if (!s_tvalid && m_tready && !m_tvalid)
                idle_cycles=idle_cycles+1;
            else
                idle_cycles=0;
            if (!s_tvalid && head<tail) begin
                drain_cycles=drain_cycles+1;
                if (drain_cycles>8) $fatal(1,"output failed to drain");
            end
            cycles=cycles+1;
            @(negedge clk);
        end
        if (accepted!=INPUTS+1) $fatal(1,"input beat missing");
        $display("PASS: %0d transactions, exhaustive keep/last masks, stalls and reset",INPUTS);
        $finish;
    end
    initial begin #200000; $fatal(1,"timed out"); end
endmodule
