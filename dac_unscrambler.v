// Data Un scrmbler //
module dac_unscrambler #(
    parameter DATA_WIDTH    = 8,
    parameter CLK_DIV       = 2,         // e.g. from 100 MHz to 50 MHz
    parameter LINE_SAMPLES  = 1056,       // Total samples per line
    parameter SYNC_SAMPLES  = 200,        // Number of samples at the start of the line used for sync/blanking
    parameter ROTATE_OFFSET = 180,        // Number of samples to rotate the active region
	parameter UNS_OFFSET    = 675         // Number of samples to skip for unsrambling data
)(
    input  wire                  CLKi,         // Main clock (e.g. 100 MHz)
	input  wire                  ADC_clki,         // Main clock (e.g. 100 MHz)
	input  wire                  DAC_clki,         // Main clock (e.g. 100 MHz)
    input  wire                  BUT1i,        // Active-low button to toggle scrambling_en
	input  wire                  BUFUL,
	output reg                   Unscramble_done, // Active high when unscrambling done
    input  wire [DATA_WIDTH-1:0] DAC_data_in,     // 8-bit Scrambled Data
    output reg  [DATA_WIDTH-1:0] DAC_data_out     // 8-bit output un-scrambled data
    
);

// Internal registers //
integer i,m,a;
localparam ADDR_WIDTH = $clog2(LINE_SAMPLES);
reg but1_prev,uns_force_reset,ADC_clk1, ADC_clk2,but2_prev;
reg fill_bff1, fill_bff2, fill_bff3, Uns_start =1'b0; 
reg uns_buffer0_full, uns_buffer1_full; // Flags indicating that a buffer is full
reg [DATA_WIDTH-1:0] uns_buffer0 [0:LINE_SAMPLES-1];
reg [DATA_WIDTH-1:0] uns_buffer1 [0:LINE_SAMPLES-1];
reg [DATA_WIDTH-1:0] temp_buffer [0:LINE_SAMPLES-1];
// read Indices for accumulating data into each buffer
reg [ADDR_WIDTH-1:0] rd_idx0, rd_idx1, pixel_contr;
reg [2:0] state;
parameter IDLE          = 3'b000,//..0
          BUFFERING     = 3'b001,//..1
		  JUMP_FORWARD  = 3'b010,//..2
		  JUMP_BACKWARD = 3'b011,//..3
		  JUMP_LAST     = 3'b100,//..4
		  UNSCRAMBLE_FINISH = 3'b101;//..5



//----------------------------//
    initial begin
        uns_buffer0_full = 1'b0;
        uns_buffer1_full = 1'b0;
		rd_idx0          = 0;
    end

// Craete a clock skew //
 always @(posedge CLKi) begin
        ADC_clk1 <= ADC_clki;
        ADC_clk2 <= ADC_clk1;		
     end 
	 
/////////////////////////////////
// Delayed BUFUL //
    always @(posedge ADC_clki) begin
        // BUFUL falling edge //
        fill_bff1 <= BUFUL;
		fill_bff2 <= fill_bff1;
		fill_bff3 <= fill_bff2;
       if ((~BUFUL) & fill_bff1 & fill_bff2 & fill_bff3)  begin
            Uns_start    <= 1;
       end else begin
            Uns_start    <= 0;
       end
		    
     end 	 
	 
	 
/////////////////////////////////
// reset and enable scrambling //
    always @(posedge CLKi) begin
        // Button detection (active-low)
        but1_prev <= BUT1i;
		but2_prev <= but1_prev;
       if ((~BUT1i) & (~but1_prev) & but2_prev)  begin
            uns_force_reset    <= 1;
       end else begin
            uns_force_reset    <= 0;
       end
		    
     end 
/////////////////////////////////	 
//Buffer filling with DAC data //	 
	always @(posedge ADC_clki) begin
        if (uns_force_reset) begin
            uns_buffer0_full  <= 1'b0;
            rd_idx0           <= 0;
			          
        end else begin
            //-------------------------------------------------------------------------
            // 1) Data Accumulation: Store line data into the available buffer
            //-------------------------------------------------------------------------
            if (BUFUL) begin
                uns_buffer0[rd_idx0] <= DAC_data_in;
                rd_idx0 <= rd_idx0 + 1;
                if (rd_idx0 == LINE_SAMPLES - 1) begin
                    uns_buffer0_full <= 1'b1;
                    rd_idx0      <= 0;
                end
            end
		end	
	end	
	 
///////////////////////////////////////
// FSM for unscrambling of DAC data // 
always @(posedge ADC_clki) begin
	if (uns_force_reset) begin
		state <= IDLE;
		
	end
	else begin
			case (state) 
			
			IDLE : begin
				// wait for release of reset //
				pixel_contr <= 0; 
				m = 0;
				Unscramble_done <= 1'b0;
				if (Uns_start) begin
					state <= BUFFERING;
				end 				
			end
			
			BUFFERING : begin
				
				if (m == SYNC_SAMPLES-2) begin 
				    state <= JUMP_FORWARD;
					end
				  
				  if (m == LINE_SAMPLES-1)begin
					  state <= JUMP_BACKWARD;
					  end
				  
                  if (m == UNS_OFFSET-1)begin
                      state <= JUMP_LAST;
                  end
                  m <= m + 1;
				  pixel_contr  <= pixel_contr + 1;
				  DAC_data_out <= uns_buffer0[m];	
			   end				  
			 
			
			JUMP_FORWARD : begin
			                m = SYNC_SAMPLES + UNS_OFFSET; 
			                state <= BUFFERING;
						  end	
						  
			JUMP_BACKWARD : begin
			                m = SYNC_SAMPLES; 
			                state <= BUFFERING;
						  end	

            JUMP_LAST : begin
			                if(pixel_contr==LINE_SAMPLES-1) begin 
				               Unscramble_done <= 1'b1;
							   state <= UNSCRAMBLE_FINISH;
				            end else begin
              				   m <= m + 1;
				               pixel_contr  <= pixel_contr + 1;
				               DAC_data_out <= uns_buffer0[m];
                            end							   
			                end		

            UNSCRAMBLE_FINISH : begin 
			                      state <= IDLE;
						      end
							  
			default : state <= IDLE;				  
     				  
                                  			
     endcase
   end
end


   
endmodule