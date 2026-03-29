module adc_dac_system #(
    parameter DATA_WIDTH    = 8,
    parameter CLK_DIV       = 2,         // e.g. from 100 MHz to 50 MHz
    parameter LINE_SAMPLES  = 1056,       // Total samples per line
    parameter SYNC_SAMPLES  = 200,        // Number of samples at the start of the line used for sync/blanking
    parameter ROTATE_OFFSET = 180         // Number of samples to rotate the active region
)(
    input  wire                  CLK,         // Main clock (e.g. 100 MHz)
	input  wire                  ADC_CLK_i,
    input  wire                  BUT1,        // Active-low button to toggle scrambling_en
    input  wire                  BUT2,        // Not used
    input  wire [DATA_WIDTH-1:0] ADC_VAL,     // 8-bit ADC data
    output reg  [DATA_WIDTH-1:0] DAC_VAL,     // 8-bit output
    output wire                  ADC_SEL,     // Unused, fixed to 0
    output wire                  ADC_CLK,     // Divided clock for ADC
    output wire                  DAC_CLK,     // Divided clock for DAC
    output reg                   LED1,        // Debug LED
    output reg                   LED2,        // Debug LED
	output reg                   BUFFUL
);

    //-------------------------------------------------------------------------
    // Clock Buffer and Divider
    //-------------------------------------------------------------------------
    wire CLK_BUF;
    reg force_reset;
	reg scrambling_en=1'b0;
    reg but1_prev, but2_prev;
	//-------------------------------------------------------------------------
	//-------------------------------------------------------------------------
    // Double Buffers for One Line (Ping-Pong)
    //-------------------------------------------------------------------------
    // We store one line in buffer0 and the next line in buffer1, etc.
    localparam ADDR_WIDTH = $clog2(LINE_SAMPLES);

    reg [DATA_WIDTH-1:0] buffer0 [0:LINE_SAMPLES-1];
    reg [DATA_WIDTH-1:0] buffer1 [0:LINE_SAMPLES-1];

    // Indices for accumulating data into each buffer
    reg [ADDR_WIDTH-1:0] in_idx0, in_idx1;
    reg buffer0_full, buffer1_full; // Flags indicating that a buffer is full

    // Output pointer and which_buf indicates which buffer is being read out
    reg [ADDR_WIDTH-1:0] out_counter;
    reg which_buf;  // 0 => reading from buffer0, 1 => reading from buffer1
	//-------------------------------------------------------------------------
	//-------------------------------------------------------------------------
    // State Registers for Toggling and Index Calculations
    //-------------------------------------------------------------------------
    reg [ADDR_WIDTH-1:0] final_index;
    reg [ADDR_WIDTH-1:0] active_counter;
	//----------------------------------
    assign CLK_BUF = CLK;
	assign ADC_CLK = ADC_CLK_i;
    assign DAC_CLK = ADC_CLK_i;

    
    // reset and enable scrambling //
    always @(posedge CLK_BUF) begin
        // Button detection (active-low)
        but1_prev <= BUT1;
		but2_prev <= but1_prev;
        if ((~BUT1) & (~but1_prev) & but2_prev) begin
            // Toggle scrambling mode and reset all pointers and buffer state
            scrambling_en   <= ~scrambling_en;
            force_reset     <= 1;
        end else begin
            force_reset     <= 0;
        end

     end 
	//----------------------------//
    initial begin
        in_idx0      = 0;
        in_idx1      = 0;
        buffer0_full = 1'b0;
        buffer1_full = 1'b0;
		BUFFUL       = 1'b0;
        out_counter  = 0;
        which_buf    = 1'b0;
        DAC_VAL      = {DATA_WIDTH{1'b0}};
    end
    
    //-------------------------------------------------------------------------
    // Combined Always Block on ADC_CLK:
    // - Detect falling edge on the active-low button to toggle scrambling_en
    // - Reset buffer state and all read/accumulation pointers when toggling occurs
    // - Perform data accumulation and output logic
    //-------------------------------------------------------------------------
    always @(posedge ADC_CLK_i) begin
        if (force_reset) begin
            // Toggle scrambling mode and reset all pointers and buffer state
            buffer0_full  <= 1'b0;
            buffer1_full  <= 1'b0;
			BUFFUL        <= 1'b0;
            out_counter   <= 0;
            which_buf     <= 1'b0;
            in_idx0       <= 0;
            in_idx1       <= 0;
        end else begin
            //-------------------------------------------------------------------------
            // 1) Data Accumulation: Store line data into the available buffer
            //-------------------------------------------------------------------------
            if (!buffer0_full) begin
                buffer0[in_idx0] <= ADC_VAL;
                in_idx0 <= in_idx0 + 1;
                if (in_idx0 == LINE_SAMPLES - 1) begin
                    buffer0_full <= 1'b1;
                    in_idx0      <= 0;
                end
            end else if (!buffer1_full) begin
                buffer1[in_idx1] <= ADC_VAL;
                in_idx1 <= in_idx1 + 1;
                if (in_idx1 == LINE_SAMPLES - 1) begin
                    buffer1_full <= 1'b1;
                    in_idx1      <= 0;
                end
            end

            //-------------------------------------------------------------------------
            // 2) Output Logic: Read from the full buffer
            //-------------------------------------------------------------------------
            if (!which_buf && buffer0_full) begin
                // Reading from buffer0
                if (out_counter < SYNC_SAMPLES)
                    final_index = out_counter;
                else begin
                    if (scrambling_en) begin
                        active_counter = out_counter - SYNC_SAMPLES;
                        final_index  = ((active_counter + ROTATE_OFFSET) % (LINE_SAMPLES - SYNC_SAMPLES))
                                       + SYNC_SAMPLES;
                    end else begin
                        final_index = out_counter;
                    end
                end
				BUFFUL  <= 1'b1;
                DAC_VAL <= buffer0[final_index];
                out_counter <= out_counter + 1;
                if (out_counter == LINE_SAMPLES - 1) begin
                    out_counter  <= 0;
                    which_buf    <= 1'b1;  // Switch to buffer1 for the next line
                    buffer0_full <= 1'b0;  // Free buffer0
					BUFFUL       <= 1'b0;
                end
            //-- Buffer 1 ------------------------------//
            end else if (which_buf && buffer1_full) begin
                // Reading from buffer1
                if (out_counter < SYNC_SAMPLES)
                    final_index = out_counter;
                else begin
                    if (scrambling_en) begin
                        active_counter = out_counter - SYNC_SAMPLES;
                        final_index  = ((active_counter + ROTATE_OFFSET) % (LINE_SAMPLES - SYNC_SAMPLES))
                                       + SYNC_SAMPLES;
                    end else begin
                        final_index = out_counter;
                    end
                end
                DAC_VAL <= buffer1[final_index];
                out_counter <= out_counter + 1;
                if (out_counter == LINE_SAMPLES - 1) begin
                    out_counter  <= 0;
                    which_buf    <= 1'b0;
                    buffer1_full <= 1'b0;
                end

            end else begin
                // If no buffer is ready, drive DAC_VAL to 0
                DAC_VAL <= {DATA_WIDTH{1'b0}};
            end
        end
    end

    //-------------------------------------------------------------------------
    // ADC_SEL and Debug LEDs
    //-------------------------------------------------------------------------
    assign ADC_SEL = 1'b0;

    initial begin
        LED1 = 1'b0;
        LED2 = 1'b0;
    end

    always @(posedge CLK_BUF) begin
        LED1 <= ~BUT1; // LED1 turns on when BUT1 is pressed (active low)
        LED2 <= ~BUT2;
    end

endmodule
