# Streaming-Video-encryption-decryption
This verilog module buffers in streaming pixel data from a video ADC into two buffers. Once one buffer is full it reads data and starts to replace from an offset pixel location and rotate the order. The encrypted data is decrypted by DAC module to return the pixel order as original. 
