# O3

O3 stands for the **O**pen-source **O**FDM simulation platform built on **O**ctave.
The platform covers the baseband processing and algorithms of an OFDM system, including:

- Modulation and demodulation
- Encoding and decoding
- Coarse and fine time synchronization
- Channel estimation (TODO)
- OFDM backscatter (TODO)

The frame structure and the transmission parameters are taken from the IEEE 802.11
standard, but they are not guaranteed to be
compatible with it.

Note that the architecture of this project is under refactoring, so some functions may
not work correctly.

## Configuration

If this is the first time to use Octave, install the Octave Forge packages from the
Octave command line:

    pkg install -forge control signal ommunications

Before running the scripts, load the package and the frame parameters:

    pkg load communications
    IEEE80211ac_GlobalVariables

## MATLAB version

The project switched to Octave in 2023, and no new features of the MATLAB version will
be considered. The MATLAB version is kept in the
[MATLAB branch](https://github.com/OctHe/OBSP/tree/MATLAB).
