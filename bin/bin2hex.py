#!/usr/bin/env python3
import sys
import os

def bin_to_hex(input_file, load_offset=0):
    # Generate output filename
    base_name = os.path.splitext(input_file)[0]
    output_file = base_name + '.hex'

    # Check if input file exists
    if not os.path.exists(input_file):
        print(f"Error: File '{input_file}' does not exist.")
        sys.exit(1)

    # First chunk address; subsequent chunks continue without a new @ line
    # (a bare @ in the middle is harmless, but we only emit it once).
    first = True
    addr = load_offset
    with open(input_file, 'rb') as infile, open(output_file, 'w') as outfile:
        outfile.write(f"  @{addr:08x}\n")
        addr += 4

        while True:
            # Read 4 bytes at a time
            chunk = infile.read(4)
            if not chunk:
                break

            # Pad with zeros if less than 4 bytes
            while len(chunk) < 4:
                chunk += b'\x00'

            # Write as hex values with space separation
            hex_values = [f"{byte:02x}" for byte in chunk]
            outfile.write(" " + " ".join(hex_values) + "\n")

    print(f"Conversion complete: {output_file} created from {input_file}"
          + (f" (load offset 0x{load_offset:08x})" if load_offset else ""))

if __name__ == "__main__":
    # Usage: bin2hex.py [-o <hex_load_offset>] FILENAME.bin
    load_offset = 0
    args = sys.argv[1:]
    if args and args[0] == "-o":
        if len(args) < 3:
            print("Usage: bin2hex.py [-o <hex_load_offset>] FILENAME.bin")
            sys.exit(1)
        load_offset = int(args[1], 0)
        args = args[2:]
    if len(args) != 1:
        print("Usage: bin2hex.py [-o <hex_load_offset>] FILENAME.bin")
        sys.exit(1)

    bin_to_hex(args[0], load_offset)
