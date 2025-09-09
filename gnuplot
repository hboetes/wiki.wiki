#!/bin/sh
gnuplot -persist << 'EOF'
set terminal pngcairo size 1000,700 enhanced font 'Sans,14'
set output 'stall.png'

# Y axis settings
set yrange [100:0]
set y2range [-90:90]           # forward/backward angle
set ylabel "Brake depth (%)" offset 2,0
set y2label "Lean angle (deg)" offset 2,0

set xlabel "Time (seconds)"
set title "Full stall / Back-fly depth plot for a 2-liner"

set grid lw 1 lc rgb "#cccccc"
set border lw 1.5
set lmargin 12
set rmargin 12

set key bottom right

# Add explanation in bottom-right corner using graph coordinates

# Inline data block:
# Format:  Time  Brake Depth  Label  LeanAngle
$DATA << EOD
0    10   "Normal flight"     0
8    90   "Minimal speed"     0
10   90   ""                  0
10.3 100  "Enter FS"          30
11   10   "Prevent Rosette"   45
11.3 70   "Stabilize"         15
12   60   "Find back fly"     0
15   50   "Hold back fly"     0
20   50   ""                  0
21.5 10   "Let it fly"        -15
22   30   "Catch the surge"   -30
23   10   ""                  -15
24   10   ""                  0
28   10   "Normal flight"     0
EOD

# Plot:
#  - Left y-axis: Brake depth
#  - Right y-axis: Lean angle (y2)
plot $DATA using 1:2 with lines smooth mcsplines lw 3 lc rgb "#0060ad" title "Brake depth", \
     '' using 1:4 with lines smooth mcsplines lw 2 lc rgb "#ff6600" axes x1y2 title "Lean angle", \
     '' using 1:2:(stringcolumn(3)) with labels offset 1,1 tc rgb "black" font ",12" notitle

EOF
