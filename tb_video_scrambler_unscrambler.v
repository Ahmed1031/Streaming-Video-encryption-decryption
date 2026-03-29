`timescale 1ns / 1ps

module tb_video_scrambler_unscrambler;

    // Parameters
    localparam DATA_WIDTH   = 8;
    localparam CLK_DIV      = 2;   
    localparam LINE_SAMPLES = 1056;  // Reduced for quick simulation
    localparam SYNC_SAMPLES = 200; 
    localparam ROTATE_OFFSET= 180; 

    // DUT I/O
    reg CLK = 0;
	reg ADC_CLK_i = 0;
    reg BUT1 = 1;
    reg BUT2 = 1;
    reg  [DATA_WIDTH-1:0] ADC_VAL;
	wire [DATA_WIDTH-1:0] DAC_USd;
    wire ADC_SEL;
    wire ADC_CLK;
    wire DAC_CLK;
    wire LED1;
    wire LED2;
	wire unsc_done;
    integer i;
    // Instantiate Device Under Test (DUT)
    video_scrambler_descrambler #(
        .DATA_WIDTH(DATA_WIDTH),
        .CLK_DIV(CLK_DIV),
        .LINE_SAMPLES(LINE_SAMPLES),
        .SYNC_SAMPLES(SYNC_SAMPLES),
        .ROTATE_OFFSET(ROTATE_OFFSET)
    ) dut (
        .CLK(CLK),
		.ADC_CLKi(ADC_CLK_i),
        .BUT1(BUT1),
        .BUT2(BUT2),
        .ADC_VAL_in(ADC_VAL),
        .DAC_VAL_USD(DAC_USd),
        .ADC_SEL(ADC_SEL),
		.unsc_done(unsc_done),
        .ADC_CLK(ADC_CLK),
        .DAC_CLK(DAC_CLK),
        .LED1(LED1),
        .LED2(LED2)
    );


    // Reseting //
	// Toggle BUT1 to enable scrambling
	initial begin
        BUT1 = 1;
		#10;
		BUT1 = 0;
		#20;
		BUT1 = 1;
		$display("--out of Reset--");
		#75;
	end	
    

    // Clock generation: 100 MHz
    // Clock generation
    initial begin
      CLK = 0;
      forever #5 CLK = ~CLK;  
    end
	
	// ADC Clock generation: 50 Mhz
    // Clock generation
    initial begin
      ADC_CLK_i = 0;
      forever #10 ADC_CLK_i = ~ADC_CLK_i;  
    end
    
	
		
    // Simulate input stimuli
    initial begin
        $display("Starting simulation...");
        
        // Wait for system reset
        #35;
        
        // Generate a ramp for ADC input for 2 lines
        
        for (i = 0; i < LINE_SAMPLES-1; i = i + 1) begin
            ADC_VAL = i;
            #20; // Allow time for ADC_CLK edge to trigger input sampling
        end
        
        wait (unsc_done == 1);
		$display("--1st data unscrambling complete--");
        // Feed another 2 lines with scrambling enabled
        for (i = 0; i < LINE_SAMPLES - 1; i = i + 3) begin
            ADC_VAL = (i + 10) % 256;
            #20;
        end
        
        // Finish simulation
        #250;
        $finish;
    end
	
	//Simulation Stopping//
	initial begin
    wait (unsc_done == 1);
    #10 $display("--> Simulation Stopping <--");
    $finish(1);
    #100;
    end
	

endmodule