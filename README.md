# O2L

O2L stands for the **O**pen-source **O**FDM simulation tool.
It covers the baseband processing and algorithms of an OFDM system, including:

- Modulation and demodulation
- Convolutional encoding and Viterbi decoding
- Coarse and fine time synchronization
- Channel estimation and equalization
- OFDM backscatter (TODO)
- BLE-to-Wi-Fi cross-technology demos
- MIMO and hybrid-duplex MIMO (HD-MIMO) simulations (TODO)

The frame structure and the transmission parameters are related to the IEEE 802.11
standard, but they are not guaranteed to be compatible with it.

Note that the architecture of this project is under refactoring, so some
functions may not work correctly.  In particular, the MIMO and HD-MIMO
simulation scripts still use the old module names and are not runnable as-is.

## Configuration

Install the required Octave Forge package from the Octave command line:

    pkg install -forge signal communications

Before running the scripts, load the package and the frame parameters:

    pkg load communications
    IEEE80211ac_GlobalVariables

Add the module directories:

    addpath('BitProcessing', 'FrequencyProcessing', 'TimeProcessing')

## MATLAB version

The project switched to Octave in 2023, and no new features of the MATLAB
version will be considered.
The MATLAB version is kept in the [MATLAB branch](https://github.com/OctHe/O2L/tree/MATLAB).
