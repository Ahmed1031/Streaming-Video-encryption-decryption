// Top Module connecting scrambler to de-scrambler //
module video_scrambler_descrambler#(

    parameter DATA_WIDTH    = 8,
    parameter CLK_DIV       = 2,         // e.g. from 100 MHz to 50 MHz
    parameter LINE_SAMPLES  = 1056,       // Total samples per line
    parameter SYNC_SAMPLES  = 200,        // Number of samples at the start of the line used for sync/blanking
    parameter ROTATE_OFFSET = 180         // Number of samples to rotate the active region
)(
    input  wire                  CLK,         // Main clock (e.g. 100 MHz)
	input  wire                  ADC_CLKi,    // ADC clock 50Mhz
    input  wire                  BUT1,        // Active-low button to toggle scrambling_en
    input  wire                  BUT2,        // Not used
    input  wire [DATA_WIDTH-1:0] ADC_VAL_in,     // 8-bit ADC data
    output wire [DATA_WIDTH-1:0] DAC_VAL_USD,    // 8-bit un-scrambled Data
	output wire                  ADC_SEL,     // Unused, fixed to 0
	output wire                  unsc_done,     // Un-scrambling done
    output wire                  ADC_CLK,     // Divided clock for ADC
    output wire                  DAC_CLK,     // Divided clock for DAC
    output wire                  LED1,        // Debug LED
    output wire                  LED2         // Debug LED

);

wire ADC_clk_o, DAC_clk_o, BUFUL;
wire [DATA_WIDTH-1:0] DAC_data;
assign ADC_CLK = ADC_clk_o;  
assign DAC_CLK = DAC_clk_o; 
// video data scrambler //
 adc_dac_system u1 ( .CLK(CLK),
                     .ADC_CLK_i(ADC_CLKi),
                     .BUT1(BUT1),
					 .BUT2(BUT2),
					 .ADC_VAL(ADC_VAL_in),
					 .DAC_VAL(DAC_data),
					 .ADC_SEL(ADC_SEL),
					 .ADC_CLK(ADC_clk_o),
					 .DAC_CLK(DAC_clk_o),
					 .LED1(LED1),
					 .LED2(LED2),
					 .BUFFUL(BUFUL));
					 
// video data un-scrambler //					 
 dac_unscrambler u2 ( .CLKi(CLK),
                      .ADC_clki(ADC_clk_o),
					  .DAC_clki(DAC_clk_o),
                      .BUT1i(BUT1),
					  .BUFUL(BUFUL),
					  .Unscramble_done(unsc_done),
                      .DAC_data_in(DAC_data),
                      .DAC_data_out(DAC_VAL_USD));

endmodule					  