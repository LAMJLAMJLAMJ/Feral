{
 "patcher": {
  "fileversion": 1,
  "appversion": {
   "major": 8,
   "minor": 6,
   "revision": 0,
   "architecture": "x64",
   "modernui": 1
  },
  "classnamespace": "box",
  "rect": [
   40,
   60,
   1440,
   1080
  ],
  "bglocked": 0,
  "openinpresentation": 1,
  "default_fontsize": 12.0,
  "default_fontface": 0,
  "default_fontname": "Arial",
  "gridonopen": 1,
  "gridsize": [
   15.0,
   15.0
  ],
  "gridsnaponopen": 1,
  "toolbarvisible": 1,
  "description": "Feral test patch for BlackHole 64ch",
  "boxes": [
   {
    "box": {
     "maxclass": "newobj",
     "text": "udpsend 127.0.0.1 9200",
     "numinlets": 1,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      450,
      640,
      168,
      22
     ],
     "id": "obj-1"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "udpreceive 9300",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      640,
      640,
      119,
      22
     ],
     "id": "obj-2"
    }
   },
   {
    "box": {
     "maxclass": "panel",
     "numinlets": 1,
     "numoutlets": 0,
     "background": 1,
     "bgcolor": [
      0.2,
      0.23,
      0.27,
      1.0
     ],
     "rounded": 8,
     "border": 0,
     "patching_rect": [
      10,
      10,
      410,
      520
     ],
     "id": "obj-3",
     "presentation": 1,
     "presentation_rect": [
      10,
      10,
      410,
      520
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "Feral test patch (BlackHole 64ch)",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 16,
     "patching_rect": [
      20,
      16,
      390,
      27
     ],
     "fontface": 1,
     "id": "obj-4",
     "presentation": 1,
     "presentation_rect": [
      20,
      16,
      390,
      27
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "Audio on:",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      20,
      50,
      60,
      20
     ],
     "id": "obj-5",
     "presentation": 1,
     "presentation_rect": [
      20,
      50,
      60,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "ezdac~",
     "numinlets": 2,
     "numoutlets": 0,
     "patching_rect": [
      80,
      42,
      36,
      36
     ],
     "id": "obj-6",
     "presentation": 1,
     "presentation_rect": [
      80,
      42,
      36,
      36
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "Max's audio device: the Feral Max aggregate (BlackHole 64ch first, then your headphones), 48 kHz.",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      125,
      44,
      285,
      34
     ],
     "linecount": 2,
     "id": "obj-7",
     "presentation": 1,
     "presentation_rect": [
      125,
      44,
      285,
      34
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "1. Test sources into Feral inputs (1 to 32)",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 13,
     "patching_rect": [
      20,
      90,
      390,
      23
     ],
     "fontface": 1,
     "id": "obj-8",
     "presentation": 1,
     "presentation_rect": [
      20,
      90,
      390,
      23
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "click every (ms)",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      20,
      118,
      95,
      20
     ],
     "id": "obj-9",
     "presentation": 1,
     "presentation_rect": [
      20,
      118,
      95,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "flonum",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      115,
      116,
      52,
      22
     ],
     "format": 6,
     "minimum": 5,
     "maximum": 5000,
     "id": "obj-10",
     "presentation": 1,
     "presentation_rect": [
      115,
      116,
      52,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess 500",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      115,
      600,
      98,
      22
     ],
     "id": "obj-11"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "file:",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      200,
      118,
      30,
      20
     ],
     "id": "obj-12",
     "presentation": 1,
     "presentation_rect": [
      200,
      118,
      30,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "open",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      232,
      116,
      44,
      22
     ],
     "id": "obj-13",
     "presentation": 1,
     "presentation_rect": [
      232,
      116,
      44,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "toggle",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "int"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      282,
      116,
      22,
      22
     ],
     "id": "obj-14",
     "presentation": 1,
     "presentation_rect": [
      282,
      116,
      22,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "play (loops)",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      308,
      118,
      90,
      20
     ],
     "id": "obj-15",
     "presentation": 1,
     "presentation_rect": [
      308,
      118,
      90,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "sfplay~ 2",
     "numinlets": 2,
     "numoutlets": 3,
     "outlettype": [
      "signal",
      "signal",
      "bang"
     ],
     "patching_rect": [
      232,
      600,
      80,
      22
     ],
     "id": "obj-16"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess loop 1",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      320,
      600,
      119,
      22
     ],
     "id": "obj-17"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "dac~ 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32",
     "numinlets": 32,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      20,
      890,
      400,
      22
     ],
     "id": "obj-18"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "Test source 1",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 12,
     "patching_rect": [
      20,
      170,
      120,
      22
     ],
     "fontface": 1,
     "id": "obj-19",
     "presentation": 1,
     "presentation_rect": [
      20,
      170,
      120,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "to Feral input",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      20,
      288,
      90,
      20
     ],
     "id": "obj-20",
     "presentation": 1,
     "presentation_rect": [
      20,
      288,
      90,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "number",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      115,
      286,
      50,
      22
     ],
     "minimum": 1,
     "maximum": 32,
     "id": "obj-21",
     "presentation": 1,
     "presentation_rect": [
      115,
      286,
      50,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess 1",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      270,
      630,
      84,
      22
     ],
     "id": "obj-22"
    }
   },
   {
    "box": {
     "maxclass": "umenu",
     "items": [
      "off",
      ",",
      "pink noise",
      ",",
      "sine",
      ",",
      "clicks",
      ",",
      "file left",
      ",",
      "file right"
     ],
     "numinlets": 1,
     "numoutlets": 3,
     "outlettype": [
      "int",
      "",
      ""
     ],
     "parameter_enable": 0,
     "patching_rect": [
      20,
      196,
      120,
      22
     ],
     "id": "obj-23",
     "presentation": 1,
     "presentation_rect": [
      20,
      196,
      120,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess 0",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      20,
      630,
      84,
      22
     ],
     "id": "obj-24"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "sine Hz",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      20,
      228,
      55,
      20
     ],
     "id": "obj-25",
     "presentation": 1,
     "presentation_rect": [
      20,
      228,
      55,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "flonum",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      80,
      226,
      60,
      22
     ],
     "format": 6,
     "minimum": 20,
     "maximum": 20000,
     "id": "obj-26",
     "presentation": 1,
     "presentation_rect": [
      80,
      226,
      60,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess 440",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      20,
      655,
      98,
      22
     ],
     "id": "obj-27"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "level dB",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      20,
      258,
      55,
      20
     ],
     "id": "obj-28",
     "presentation": 1,
     "presentation_rect": [
      20,
      258,
      55,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "flonum",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      80,
      256,
      60,
      22
     ],
     "format": 6,
     "minimum": -90,
     "maximum": 0,
     "id": "obj-29",
     "presentation": 1,
     "presentation_rect": [
      80,
      256,
      60,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess -20",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      20,
      680,
      98,
      22
     ],
     "id": "obj-30"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "pink~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "signal"
     ],
     "patching_rect": [
      20,
      710,
      49,
      22
     ],
     "id": "obj-31"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "cycle~",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      "signal"
     ],
     "patching_rect": [
      70,
      710,
      56,
      22
     ],
     "id": "obj-32"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "train~ 500 0.002",
     "numinlets": 3,
     "numoutlets": 1,
     "outlettype": [
      "signal"
     ],
     "patching_rect": [
      126,
      710,
      90,
      22
     ],
     "id": "obj-33"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "selector~ 5",
     "numinlets": 6,
     "numoutlets": 1,
     "outlettype": [
      "signal"
     ],
     "patching_rect": [
      20,
      740,
      130,
      22
     ],
     "id": "obj-34"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "dbtoa",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      20,
      770,
      49,
      22
     ],
     "id": "obj-35"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "$1 20",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      70,
      770,
      47,
      22
     ],
     "id": "obj-36"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "line~",
     "numinlets": 2,
     "numoutlets": 2,
     "outlettype": [
      "signal",
      "bang"
     ],
     "patching_rect": [
      120,
      770,
      49,
      22
     ],
     "id": "obj-37"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "*~",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      "signal"
     ],
     "patching_rect": [
      20,
      800,
      60,
      22
     ],
     "id": "obj-38"
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      170,
      196,
      16,
      82
     ],
     "id": "obj-39",
     "presentation": 1,
     "presentation_rect": [
      170,
      196,
      16,
      82
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "gate~ 32",
     "numinlets": 2,
     "numoutlets": 32,
     "outlettype": [
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal"
     ],
     "patching_rect": [
      20,
      830,
      90,
      22
     ],
     "id": "obj-40"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "Test source 2",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 12,
     "patching_rect": [
      220,
      170,
      120,
      22
     ],
     "fontface": 1,
     "id": "obj-41",
     "presentation": 1,
     "presentation_rect": [
      220,
      170,
      120,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "to Feral input",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      220,
      288,
      90,
      20
     ],
     "id": "obj-42",
     "presentation": 1,
     "presentation_rect": [
      220,
      288,
      90,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "number",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      315,
      286,
      50,
      22
     ],
     "minimum": 1,
     "maximum": 32,
     "id": "obj-43",
     "presentation": 1,
     "presentation_rect": [
      315,
      286,
      50,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess 2",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      470,
      630,
      84,
      22
     ],
     "id": "obj-44"
    }
   },
   {
    "box": {
     "maxclass": "umenu",
     "items": [
      "off",
      ",",
      "pink noise",
      ",",
      "sine",
      ",",
      "clicks",
      ",",
      "file left",
      ",",
      "file right"
     ],
     "numinlets": 1,
     "numoutlets": 3,
     "outlettype": [
      "int",
      "",
      ""
     ],
     "parameter_enable": 0,
     "patching_rect": [
      220,
      196,
      120,
      22
     ],
     "id": "obj-45",
     "presentation": 1,
     "presentation_rect": [
      220,
      196,
      120,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess 0",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      220,
      630,
      84,
      22
     ],
     "id": "obj-46"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "sine Hz",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      220,
      228,
      55,
      20
     ],
     "id": "obj-47",
     "presentation": 1,
     "presentation_rect": [
      220,
      228,
      55,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "flonum",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      280,
      226,
      60,
      22
     ],
     "format": 6,
     "minimum": 20,
     "maximum": 20000,
     "id": "obj-48",
     "presentation": 1,
     "presentation_rect": [
      280,
      226,
      60,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess 660",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      220,
      655,
      98,
      22
     ],
     "id": "obj-49"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "level dB",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      220,
      258,
      55,
      20
     ],
     "id": "obj-50",
     "presentation": 1,
     "presentation_rect": [
      220,
      258,
      55,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "flonum",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      280,
      256,
      60,
      22
     ],
     "format": 6,
     "minimum": -90,
     "maximum": 0,
     "id": "obj-51",
     "presentation": 1,
     "presentation_rect": [
      280,
      256,
      60,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess -20",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      220,
      680,
      98,
      22
     ],
     "id": "obj-52"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "pink~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "signal"
     ],
     "patching_rect": [
      220,
      710,
      49,
      22
     ],
     "id": "obj-53"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "cycle~",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      "signal"
     ],
     "patching_rect": [
      270,
      710,
      56,
      22
     ],
     "id": "obj-54"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "train~ 500 0.002",
     "numinlets": 3,
     "numoutlets": 1,
     "outlettype": [
      "signal"
     ],
     "patching_rect": [
      326,
      710,
      90,
      22
     ],
     "id": "obj-55"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "selector~ 5",
     "numinlets": 6,
     "numoutlets": 1,
     "outlettype": [
      "signal"
     ],
     "patching_rect": [
      220,
      740,
      130,
      22
     ],
     "id": "obj-56"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "dbtoa",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      220,
      770,
      49,
      22
     ],
     "id": "obj-57"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "$1 20",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      270,
      770,
      47,
      22
     ],
     "id": "obj-58"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "line~",
     "numinlets": 2,
     "numoutlets": 2,
     "outlettype": [
      "signal",
      "bang"
     ],
     "patching_rect": [
      320,
      770,
      49,
      22
     ],
     "id": "obj-59"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "*~",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      "signal"
     ],
     "patching_rect": [
      220,
      800,
      60,
      22
     ],
     "id": "obj-60"
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      370,
      196,
      16,
      82
     ],
     "id": "obj-61",
     "presentation": 1,
     "presentation_rect": [
      370,
      196,
      16,
      82
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "gate~ 32",
     "numinlets": 2,
     "numoutlets": 32,
     "outlettype": [
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal"
     ],
     "patching_rect": [
      220,
      830,
      90,
      22
     ],
     "id": "obj-62"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "Pick a signal and the Feral input it feeds (two on the same input add up). Feral's inputs are not limited, so keep the level low. Max must play nothing else on channels 33-60 (BlackHole would add it into the meters).",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      20,
      318,
      390,
      62
     ],
     "linecount": 4,
     "id": "obj-63",
     "presentation": 1,
     "presentation_rect": [
      20,
      318,
      390,
      62
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "File: open a sound file, tick play; file left/right are its two channels.",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      20,
      384,
      390,
      20
     ],
     "id": "obj-64",
     "presentation": 1,
     "presentation_rect": [
      20,
      384,
      390,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "panel",
     "numinlets": 1,
     "numoutlets": 0,
     "background": 1,
     "bgcolor": [
      0.2,
      0.24,
      0.22,
      1.0
     ],
     "rounded": 8,
     "border": 0,
     "patching_rect": [
      430,
      10,
      560,
      520
     ],
     "id": "obj-65",
     "presentation": 1,
     "presentation_rect": [
      430,
      10,
      560,
      520
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "2. Plan: drag a source (or click to put the picked one there)",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 13,
     "patching_rect": [
      440,
      16,
      540,
      23
     ],
     "fontface": 1,
     "id": "obj-66",
     "presentation": 1,
     "presentation_rect": [
      440,
      16,
      540,
      23
     ]
    }
   },
   {
    "box": {
     "maxclass": "jsui",
     "filename": "feral-plan.js",
     "numinlets": 1,
     "numoutlets": 4,
     "outlettype": [
      "",
      "",
      "",
      ""
     ],
     "parameter_enable": 0,
     "jsarguments": [],
     "patching_rect": [
      440,
      42,
      360,
      330
     ],
     "id": "obj-67",
     "presentation": 1,
     "presentation_rect": [
      440,
      42,
      360,
      330
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "picked source",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      812,
      44,
      90,
      20
     ],
     "id": "obj-68",
     "presentation": 1,
     "presentation_rect": [
      812,
      44,
      90,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "number",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      907,
      42,
      70,
      22
     ],
     "minimum": 1,
     "maximum": 128,
     "id": "obj-69",
     "presentation": 1,
     "presentation_rect": [
      907,
      42,
      70,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "select $1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      820,
      600,
      75,
      22
     ],
     "id": "obj-70"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "height m",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      812,
      74,
      90,
      20
     ],
     "id": "obj-71",
     "presentation": 1,
     "presentation_rect": [
      812,
      74,
      90,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "flonum",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      907,
      72,
      70,
      22
     ],
     "format": 6,
     "minimum": -5,
     "maximum": 30,
     "id": "obj-72",
     "presentation": 1,
     "presentation_rect": [
      907,
      72,
      70,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "height $1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      820,
      625,
      75,
      22
     ],
     "id": "obj-73"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "orbit",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      812,
      112,
      90,
      20
     ],
     "id": "obj-74",
     "presentation": 1,
     "presentation_rect": [
      812,
      112,
      90,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "toggle",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "int"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      907,
      110,
      22,
      22
     ],
     "id": "obj-75",
     "presentation": 1,
     "presentation_rect": [
      907,
      110,
      22,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "orbit $1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      820,
      650,
      68,
      22
     ],
     "id": "obj-76"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "radius m",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      812,
      140,
      90,
      20
     ],
     "id": "obj-77",
     "presentation": 1,
     "presentation_rect": [
      812,
      140,
      90,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "flonum",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      907,
      138,
      70,
      22
     ],
     "format": 6,
     "minimum": 0.1,
     "maximum": 50,
     "id": "obj-78",
     "presentation": 1,
     "presentation_rect": [
      907,
      138,
      70,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "orbitradius $1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      820,
      675,
      110,
      22
     ],
     "id": "obj-79"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess 6",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      940,
      675,
      84,
      22
     ],
     "id": "obj-80"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "seconds / turn",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      812,
      168,
      95,
      20
     ],
     "id": "obj-81",
     "presentation": 1,
     "presentation_rect": [
      812,
      168,
      95,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "flonum",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      907,
      166,
      70,
      22
     ],
     "format": 6,
     "minimum": 1,
     "maximum": 600,
     "id": "obj-82",
     "presentation": 1,
     "presentation_rect": [
      907,
      166,
      70,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "orbitseconds $1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      820,
      700,
      117,
      22
     ],
     "id": "obj-83"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess 20",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      940,
      700,
      91,
      22
     ],
     "id": "obj-84"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "resend",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      812,
      204,
      56,
      22
     ],
     "id": "obj-85",
     "presentation": 1,
     "presentation_rect": [
      812,
      204,
      56,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "send all positions again",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      874,
      206,
      110,
      20
     ],
     "id": "obj-86",
     "presentation": 1,
     "presentation_rect": [
      874,
      206,
      110,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "dropfile",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      ""
     ],
     "patching_rect": [
      812,
      240,
      168,
      40
     ],
     "id": "obj-87",
     "presentation": 1,
     "presentation_rect": [
      812,
      240,
      168,
      40
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "Speakers come from Feral when the patch subscribes. Without the engine, drop a .feralshow on the box above.",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 10,
     "patching_rect": [
      812,
      284,
      170,
      45
     ],
     "linecount": 3,
     "id": "obj-88",
     "presentation": 1,
     "presentation_rect": [
      812,
      284,
      170,
      45
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "prepend readshow",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      820,
      725,
      126,
      22
     ],
     "id": "obj-89"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "Engine:",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 12,
     "patching_rect": [
      440,
      386,
      50,
      22
     ],
     "fontface": 1,
     "id": "obj-90",
     "presentation": 1,
     "presentation_rect": [
      440,
      386,
      50,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/ping",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      494,
      384,
      80,
      22
     ],
     "id": "obj-91",
     "presentation": 1,
     "presentation_rect": [
      494,
      384,
      80,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/go",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      580,
      384,
      70,
      22
     ],
     "id": "obj-92",
     "presentation": 1,
     "presentation_rect": [
      580,
      384,
      70,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/stop",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      656,
      384,
      80,
      22
     ],
     "id": "obj-93",
     "presentation": 1,
     "presentation_rect": [
      656,
      384,
      80,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/subscribe 9300",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      742,
      384,
      150,
      22
     ],
     "id": "obj-94",
     "presentation": 1,
     "presentation_rect": [
      742,
      384,
      150,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "delay 500",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      "bang"
     ],
     "patching_rect": [
      640,
      600,
      77,
      22
     ],
     "id": "obj-95"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadbang",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "bang"
     ],
     "patching_rect": [
      640,
      575,
      70,
      22
     ],
     "id": "obj-96"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      440,
      416,
      540,
      22
     ],
     "id": "obj-97",
     "presentation": 1,
     "presentation_rect": [
      440,
      416,
      540,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "The line above shows the current cue. Subscribe (done when the patch opens; again after an engine restart) makes the engine send its speakers, source moves and the cue to port 9300. Ping answers and errors show in Feral's Window > Control monitor.",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 10,
     "patching_rect": [
      440,
      446,
      540,
      45
     ],
     "linecount": 3,
     "id": "obj-98",
     "presentation": 1,
     "presentation_rect": [
      440,
      446,
      540,
      45
     ]
    }
   },
   {
    "box": {
     "maxclass": "panel",
     "numinlets": 1,
     "numoutlets": 0,
     "background": 1,
     "bgcolor": [
      0.25,
      0.22,
      0.2,
      1.0
     ],
     "rounded": 8,
     "border": 0,
     "patching_rect": [
      1000,
      10,
      430,
      520
     ],
     "id": "obj-99",
     "presentation": 1,
     "presentation_rect": [
      1000,
      10,
      430,
      520
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "3. Sources (OSC)",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 13,
     "patching_rect": [
      1010,
      16,
      410,
      23
     ],
     "fontface": 1,
     "id": "obj-100",
     "presentation": 1,
     "presentation_rect": [
      1010,
      16,
      410,
      23
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "Source 1",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 12,
     "patching_rect": [
      1010,
      46,
      120,
      22
     ],
     "fontface": 1,
     "id": "obj-101",
     "presentation": 1,
     "presentation_rect": [
      1010,
      46,
      120,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "gain dB",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      1010,
      74,
      80,
      20
     ],
     "id": "obj-102",
     "presentation": 1,
     "presentation_rect": [
      1010,
      74,
      80,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "flonum",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      1095,
      72,
      60,
      22
     ],
     "format": 6,
     "minimum": -90,
     "maximum": 12,
     "id": "obj-103",
     "presentation": 1,
     "presentation_rect": [
      1095,
      72,
      60,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess set 0",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1000,
      760,
      112,
      22
     ],
     "id": "obj-104"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/source/1/gain $1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1000,
      785,
      173,
      22
     ],
     "id": "obj-105"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "mute",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      1010,
      102,
      80,
      20
     ],
     "id": "obj-106",
     "presentation": 1,
     "presentation_rect": [
      1010,
      102,
      80,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "toggle",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "int"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      1095,
      100,
      22,
      22
     ],
     "id": "obj-107",
     "presentation": 1,
     "presentation_rect": [
      1095,
      100,
      22,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/source/1/mute $1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1000,
      810,
      173,
      22
     ],
     "id": "obj-108"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "room",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      1010,
      132,
      40,
      20
     ],
     "id": "obj-109",
     "presentation": 1,
     "presentation_rect": [
      1010,
      132,
      40,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/source/1/room 1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1050,
      130,
      155,
      22
     ],
     "id": "obj-110",
     "presentation": 1,
     "presentation_rect": [
      1050,
      130,
      155,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/source/1/room 2",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1050,
      156,
      155,
      22
     ],
     "id": "obj-111",
     "presentation": 1,
     "presentation_rect": [
      1050,
      156,
      155,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/source/1/room off",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1050,
      182,
      155,
      22
     ],
     "id": "obj-112",
     "presentation": 1,
     "presentation_rect": [
      1050,
      182,
      155,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "reverb send dB",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      1010,
      212,
      85,
      20
     ],
     "id": "obj-113",
     "presentation": 1,
     "presentation_rect": [
      1010,
      212,
      85,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "flonum",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      1095,
      210,
      60,
      22
     ],
     "format": 6,
     "minimum": -90,
     "maximum": 12,
     "id": "obj-114",
     "presentation": 1,
     "presentation_rect": [
      1095,
      210,
      60,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess set 0",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1000,
      835,
      112,
      22
     ],
     "id": "obj-115"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/source/1/reverb $1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1000,
      860,
      187,
      22
     ],
     "id": "obj-116"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "early reflections",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      1010,
      240,
      85,
      20
     ],
     "id": "obj-117",
     "presentation": 1,
     "presentation_rect": [
      1010,
      240,
      85,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "toggle",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "int"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      1095,
      238,
      22,
      22
     ],
     "id": "obj-118",
     "presentation": 1,
     "presentation_rect": [
      1095,
      238,
      22,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "sel 0",
     "numinlets": 2,
     "numoutlets": 2,
     "outlettype": [
      "bang",
      ""
     ],
     "patching_rect": [
      1000,
      885,
      49,
      22
     ],
     "id": "obj-119"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/source/1/early off",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1000,
      910,
      187,
      22
     ],
     "id": "obj-120"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/source/1/early 0",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1000,
      935,
      173,
      22
     ],
     "id": "obj-121"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/source/1/release",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1010,
      270,
      195,
      22
     ],
     "id": "obj-122",
     "presentation": 1,
     "presentation_rect": [
      1010,
      270,
      195,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "Source 2",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 12,
     "patching_rect": [
      1220,
      46,
      120,
      22
     ],
     "fontface": 1,
     "id": "obj-123",
     "presentation": 1,
     "presentation_rect": [
      1220,
      46,
      120,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "gain dB",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      1220,
      74,
      80,
      20
     ],
     "id": "obj-124",
     "presentation": 1,
     "presentation_rect": [
      1220,
      74,
      80,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "flonum",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      1305,
      72,
      60,
      22
     ],
     "format": 6,
     "minimum": -90,
     "maximum": 12,
     "id": "obj-125",
     "presentation": 1,
     "presentation_rect": [
      1305,
      72,
      60,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess set 0",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1220,
      760,
      112,
      22
     ],
     "id": "obj-126"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/source/2/gain $1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1220,
      785,
      173,
      22
     ],
     "id": "obj-127"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "mute",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      1220,
      102,
      80,
      20
     ],
     "id": "obj-128",
     "presentation": 1,
     "presentation_rect": [
      1220,
      102,
      80,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "toggle",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "int"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      1305,
      100,
      22,
      22
     ],
     "id": "obj-129",
     "presentation": 1,
     "presentation_rect": [
      1305,
      100,
      22,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/source/2/mute $1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1220,
      810,
      173,
      22
     ],
     "id": "obj-130"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "room",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      1220,
      132,
      40,
      20
     ],
     "id": "obj-131",
     "presentation": 1,
     "presentation_rect": [
      1220,
      132,
      40,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/source/2/room 1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1260,
      130,
      155,
      22
     ],
     "id": "obj-132",
     "presentation": 1,
     "presentation_rect": [
      1260,
      130,
      155,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/source/2/room 2",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1260,
      156,
      155,
      22
     ],
     "id": "obj-133",
     "presentation": 1,
     "presentation_rect": [
      1260,
      156,
      155,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/source/2/room off",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1260,
      182,
      155,
      22
     ],
     "id": "obj-134",
     "presentation": 1,
     "presentation_rect": [
      1260,
      182,
      155,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "reverb send dB",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      1220,
      212,
      85,
      20
     ],
     "id": "obj-135",
     "presentation": 1,
     "presentation_rect": [
      1220,
      212,
      85,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "flonum",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      1305,
      210,
      60,
      22
     ],
     "format": 6,
     "minimum": -90,
     "maximum": 12,
     "id": "obj-136",
     "presentation": 1,
     "presentation_rect": [
      1305,
      210,
      60,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess set 0",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1220,
      835,
      112,
      22
     ],
     "id": "obj-137"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/source/2/reverb $1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1220,
      860,
      187,
      22
     ],
     "id": "obj-138"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "early reflections",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      1220,
      240,
      85,
      20
     ],
     "id": "obj-139",
     "presentation": 1,
     "presentation_rect": [
      1220,
      240,
      85,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "toggle",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "int"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      1305,
      238,
      22,
      22
     ],
     "id": "obj-140",
     "presentation": 1,
     "presentation_rect": [
      1305,
      238,
      22,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "sel 0",
     "numinlets": 2,
     "numoutlets": 2,
     "outlettype": [
      "bang",
      ""
     ],
     "patching_rect": [
      1220,
      885,
      49,
      22
     ],
     "id": "obj-141"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/source/2/early off",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1220,
      910,
      187,
      22
     ],
     "id": "obj-142"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/source/2/early 0",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1220,
      935,
      173,
      22
     ],
     "id": "obj-143"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/source/2/release",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1220,
      270,
      195,
      22
     ],
     "id": "obj-144",
     "presentation": 1,
     "presentation_rect": [
      1220,
      270,
      195,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "Room, reverb and early reflections need a room: add Room 1 (and 2) in Feral's sidebar > Rooms first, or the engine refuses them (the Control monitor says why). Release hands a source back to cues; the plan, gain and room messages take it over.",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      1010,
      310,
      410,
      62
     ],
     "linecount": 4,
     "id": "obj-145",
     "presentation": 1,
     "presentation_rect": [
      1010,
      310,
      410,
      62
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "Early reflections tick: on at 0 dB, off when unticked.",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      1010,
      380,
      410,
      20
     ],
     "id": "obj-146",
     "presentation": 1,
     "presentation_rect": [
      1010,
      380,
      410,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "panel",
     "numinlets": 1,
     "numoutlets": 0,
     "background": 1,
     "bgcolor": [
      0.21,
      0.21,
      0.24,
      1.0
     ],
     "rounded": 8,
     "border": 0,
     "patching_rect": [
      10,
      540,
      1420,
      290
     ],
     "id": "obj-147",
     "presentation": 1,
     "presentation_rect": [
      10,
      540,
      1420,
      290
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "4. Feral's outputs 1-26 (BlackHole 33-58) and the binaural monitor (59-60)",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 13,
     "patching_rect": [
      20,
      546,
      700,
      23
     ],
     "fontface": 1,
     "id": "obj-148",
     "presentation": 1,
     "presentation_rect": [
      20,
      546,
      700,
      23
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "adc~ 33 34 35 36 37 38 39 40 41 42 43 44 45 46 47 48 49 50 51 52 53 54 55 56 57 58 59 60",
     "numinlets": 1,
     "numoutlets": 28,
     "outlettype": [
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal",
      "signal"
     ],
     "patching_rect": [
      20,
      1000,
      1150,
      22
     ],
     "id": "obj-149"
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      32,
      580,
      16,
      160
     ],
     "id": "obj-150",
     "presentation": 1,
     "presentation_rect": [
      32,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "1",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      30,
      744,
      26,
      20
     ],
     "id": "obj-151",
     "presentation": 1,
     "presentation_rect": [
      30,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      72,
      580,
      16,
      160
     ],
     "id": "obj-152",
     "presentation": 1,
     "presentation_rect": [
      72,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "2",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      70,
      744,
      26,
      20
     ],
     "id": "obj-153",
     "presentation": 1,
     "presentation_rect": [
      70,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      112,
      580,
      16,
      160
     ],
     "id": "obj-154",
     "presentation": 1,
     "presentation_rect": [
      112,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "3",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      110,
      744,
      26,
      20
     ],
     "id": "obj-155",
     "presentation": 1,
     "presentation_rect": [
      110,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      152,
      580,
      16,
      160
     ],
     "id": "obj-156",
     "presentation": 1,
     "presentation_rect": [
      152,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "4",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      150,
      744,
      26,
      20
     ],
     "id": "obj-157",
     "presentation": 1,
     "presentation_rect": [
      150,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      192,
      580,
      16,
      160
     ],
     "id": "obj-158",
     "presentation": 1,
     "presentation_rect": [
      192,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "5",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      190,
      744,
      26,
      20
     ],
     "id": "obj-159",
     "presentation": 1,
     "presentation_rect": [
      190,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      232,
      580,
      16,
      160
     ],
     "id": "obj-160",
     "presentation": 1,
     "presentation_rect": [
      232,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "6",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      230,
      744,
      26,
      20
     ],
     "id": "obj-161",
     "presentation": 1,
     "presentation_rect": [
      230,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      272,
      580,
      16,
      160
     ],
     "id": "obj-162",
     "presentation": 1,
     "presentation_rect": [
      272,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "7",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      270,
      744,
      26,
      20
     ],
     "id": "obj-163",
     "presentation": 1,
     "presentation_rect": [
      270,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      312,
      580,
      16,
      160
     ],
     "id": "obj-164",
     "presentation": 1,
     "presentation_rect": [
      312,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "8",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      310,
      744,
      26,
      20
     ],
     "id": "obj-165",
     "presentation": 1,
     "presentation_rect": [
      310,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      352,
      580,
      16,
      160
     ],
     "id": "obj-166",
     "presentation": 1,
     "presentation_rect": [
      352,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "9",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      350,
      744,
      26,
      20
     ],
     "id": "obj-167",
     "presentation": 1,
     "presentation_rect": [
      350,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      392,
      580,
      16,
      160
     ],
     "id": "obj-168",
     "presentation": 1,
     "presentation_rect": [
      392,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "10",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      390,
      744,
      26,
      20
     ],
     "id": "obj-169",
     "presentation": 1,
     "presentation_rect": [
      390,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      432,
      580,
      16,
      160
     ],
     "id": "obj-170",
     "presentation": 1,
     "presentation_rect": [
      432,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "11",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      430,
      744,
      26,
      20
     ],
     "id": "obj-171",
     "presentation": 1,
     "presentation_rect": [
      430,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      472,
      580,
      16,
      160
     ],
     "id": "obj-172",
     "presentation": 1,
     "presentation_rect": [
      472,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "12",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      470,
      744,
      26,
      20
     ],
     "id": "obj-173",
     "presentation": 1,
     "presentation_rect": [
      470,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      512,
      580,
      16,
      160
     ],
     "id": "obj-174",
     "presentation": 1,
     "presentation_rect": [
      512,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "13",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      510,
      744,
      26,
      20
     ],
     "id": "obj-175",
     "presentation": 1,
     "presentation_rect": [
      510,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      552,
      580,
      16,
      160
     ],
     "id": "obj-176",
     "presentation": 1,
     "presentation_rect": [
      552,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "14",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      550,
      744,
      26,
      20
     ],
     "id": "obj-177",
     "presentation": 1,
     "presentation_rect": [
      550,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      592,
      580,
      16,
      160
     ],
     "id": "obj-178",
     "presentation": 1,
     "presentation_rect": [
      592,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "15",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      590,
      744,
      26,
      20
     ],
     "id": "obj-179",
     "presentation": 1,
     "presentation_rect": [
      590,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      632,
      580,
      16,
      160
     ],
     "id": "obj-180",
     "presentation": 1,
     "presentation_rect": [
      632,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "16",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      630,
      744,
      26,
      20
     ],
     "id": "obj-181",
     "presentation": 1,
     "presentation_rect": [
      630,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      672,
      580,
      16,
      160
     ],
     "id": "obj-182",
     "presentation": 1,
     "presentation_rect": [
      672,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "17",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      670,
      744,
      26,
      20
     ],
     "id": "obj-183",
     "presentation": 1,
     "presentation_rect": [
      670,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      712,
      580,
      16,
      160
     ],
     "id": "obj-184",
     "presentation": 1,
     "presentation_rect": [
      712,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "18",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      710,
      744,
      26,
      20
     ],
     "id": "obj-185",
     "presentation": 1,
     "presentation_rect": [
      710,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      752,
      580,
      16,
      160
     ],
     "id": "obj-186",
     "presentation": 1,
     "presentation_rect": [
      752,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "19",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      750,
      744,
      26,
      20
     ],
     "id": "obj-187",
     "presentation": 1,
     "presentation_rect": [
      750,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      792,
      580,
      16,
      160
     ],
     "id": "obj-188",
     "presentation": 1,
     "presentation_rect": [
      792,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "20",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      790,
      744,
      26,
      20
     ],
     "id": "obj-189",
     "presentation": 1,
     "presentation_rect": [
      790,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      832,
      580,
      16,
      160
     ],
     "id": "obj-190",
     "presentation": 1,
     "presentation_rect": [
      832,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "21",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      830,
      744,
      26,
      20
     ],
     "id": "obj-191",
     "presentation": 1,
     "presentation_rect": [
      830,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      872,
      580,
      16,
      160
     ],
     "id": "obj-192",
     "presentation": 1,
     "presentation_rect": [
      872,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "22",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      870,
      744,
      26,
      20
     ],
     "id": "obj-193",
     "presentation": 1,
     "presentation_rect": [
      870,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      912,
      580,
      16,
      160
     ],
     "id": "obj-194",
     "presentation": 1,
     "presentation_rect": [
      912,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "23",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      910,
      744,
      26,
      20
     ],
     "id": "obj-195",
     "presentation": 1,
     "presentation_rect": [
      910,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      952,
      580,
      16,
      160
     ],
     "id": "obj-196",
     "presentation": 1,
     "presentation_rect": [
      952,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "24",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      950,
      744,
      26,
      20
     ],
     "id": "obj-197",
     "presentation": 1,
     "presentation_rect": [
      950,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      992,
      580,
      16,
      160
     ],
     "id": "obj-198",
     "presentation": 1,
     "presentation_rect": [
      992,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "25",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      990,
      744,
      26,
      20
     ],
     "id": "obj-199",
     "presentation": 1,
     "presentation_rect": [
      990,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      1032,
      580,
      16,
      160
     ],
     "id": "obj-200",
     "presentation": 1,
     "presentation_rect": [
      1032,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "26",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      1030,
      744,
      26,
      20
     ],
     "id": "obj-201",
     "presentation": 1,
     "presentation_rect": [
      1030,
      744,
      26,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      1080,
      580,
      16,
      160
     ],
     "id": "obj-202",
     "presentation": 1,
     "presentation_rect": [
      1080,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "L",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      1083,
      744,
      20,
      20
     ],
     "id": "obj-203",
     "presentation": 1,
     "presentation_rect": [
      1083,
      744,
      20,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "meter~",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      1106,
      580,
      16,
      160
     ],
     "id": "obj-204",
     "presentation": 1,
     "presentation_rect": [
      1106,
      580,
      16,
      160
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "R",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      1109,
      744,
      20,
      20
     ],
     "id": "obj-205",
     "presentation": 1,
     "presentation_rect": [
      1109,
      744,
      20,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "Binaural",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      1072,
      762,
      60,
      18
     ],
     "id": "obj-206",
     "presentation": 1,
     "presentation_rect": [
      1072,
      762,
      60,
      18
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "Headphones hear",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 12,
     "patching_rect": [
      1160,
      580,
      150,
      22
     ],
     "fontface": 1,
     "id": "obj-207",
     "presentation": 1,
     "presentation_rect": [
      1160,
      580,
      150,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "umenu",
     "items": [
      "Binaural (59-60)",
      ",",
      "Output 1",
      ",",
      "Output 2",
      ",",
      "Output 3",
      ",",
      "Output 4",
      ",",
      "Output 5",
      ",",
      "Output 6",
      ",",
      "Output 7",
      ",",
      "Output 8",
      ",",
      "Output 9",
      ",",
      "Output 10",
      ",",
      "Output 11",
      ",",
      "Output 12",
      ",",
      "Output 13",
      ",",
      "Output 14",
      ",",
      "Output 15",
      ",",
      "Output 16",
      ",",
      "Output 17",
      ",",
      "Output 18",
      ",",
      "Output 19",
      ",",
      "Output 20",
      ",",
      "Output 21",
      ",",
      "Output 22",
      ",",
      "Output 23",
      ",",
      "Output 24",
      ",",
      "Output 25",
      ",",
      "Output 26"
     ],
     "numinlets": 1,
     "numoutlets": 3,
     "outlettype": [
      "int",
      "",
      ""
     ],
     "parameter_enable": 0,
     "patching_rect": [
      1160,
      602,
      170,
      22
     ],
     "id": "obj-208",
     "presentation": 1,
     "presentation_rect": [
      1160,
      602,
      170,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess 0",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      20,
      1040,
      84,
      22
     ],
     "id": "obj-209"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "+ 1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      "int"
     ],
     "patching_rect": [
      20,
      1065,
      40,
      22
     ],
     "id": "obj-210"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "selector~ 27 1",
     "numinlets": 28,
     "numoutlets": 1,
     "outlettype": [
      "signal"
     ],
     "patching_rect": [
      20,
      1090,
      110,
      22
     ],
     "id": "obj-211"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "selector~ 27 1",
     "numinlets": 28,
     "numoutlets": 1,
     "outlettype": [
      "signal"
     ],
     "patching_rect": [
      140,
      1090,
      110,
      22
     ],
     "id": "obj-212"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "level dB",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      1160,
      638,
      80,
      20
     ],
     "id": "obj-213",
     "presentation": 1,
     "presentation_rect": [
      1160,
      638,
      80,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "flonum",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      1270,
      636,
      60,
      22
     ],
     "format": 6,
     "minimum": -90,
     "maximum": 12,
     "id": "obj-214",
     "presentation": 1,
     "presentation_rect": [
      1270,
      636,
      60,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess 0",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      280,
      1040,
      84,
      22
     ],
     "id": "obj-215"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "dbtoa",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      280,
      1065,
      49,
      22
     ],
     "id": "obj-216"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "$1 20",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      330,
      1065,
      47,
      22
     ],
     "id": "obj-217"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "line~",
     "numinlets": 2,
     "numoutlets": 2,
     "outlettype": [
      "signal",
      "bang"
     ],
     "patching_rect": [
      380,
      1065,
      49,
      22
     ],
     "id": "obj-218"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "*~",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      "signal"
     ],
     "patching_rect": [
      20,
      1120,
      50,
      22
     ],
     "id": "obj-219"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "*~",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      "signal"
     ],
     "patching_rect": [
      140,
      1120,
      50,
      22
     ],
     "id": "obj-220"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "dac~ 65 66",
     "numinlets": 2,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      20,
      1180,
      170,
      22
     ],
     "id": "obj-221"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "headphones on",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      1160,
      668,
      100,
      20
     ],
     "id": "obj-222",
     "presentation": 1,
     "presentation_rect": [
      1160,
      668,
      100,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "number",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      1270,
      666,
      60,
      22
     ],
     "minimum": 3,
     "maximum": 512,
     "id": "obj-223",
     "presentation": 1,
     "presentation_rect": [
      1270,
      666,
      60,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess set 65",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      480,
      1040,
      119,
      22
     ],
     "id": "obj-224"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "and the next channel of the aggregate",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 10,
     "patching_rect": [
      1160,
      692,
      250,
      19
     ],
     "id": "obj-225",
     "presentation": 1,
     "presentation_rect": [
      1160,
      692,
      250,
      19
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "t i i",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "int",
      "int"
     ],
     "patching_rect": [
      480,
      1065,
      40,
      22
     ],
     "id": "obj-226"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "+ 1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      "int"
     ],
     "patching_rect": [
      530,
      1090,
      36,
      22
     ],
     "id": "obj-227"
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "pack i i",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      480,
      1120,
      60,
      22
     ],
     "id": "obj-228"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "set $1 $2",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      480,
      1150,
      75,
      22
     ],
     "id": "obj-229"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "Binaural needs Feral's Audio > Patch > Outputs: Binaural L and R on card outputs 59 and 60. Pick an output above to hear one speaker feed on both ears.",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 10,
     "patching_rect": [
      1160,
      716,
      260,
      58
     ],
     "linecount": 4,
     "id": "obj-230",
     "presentation": 1,
     "presentation_rect": [
      1160,
      716,
      260,
      58
     ]
    }
   },
   {
    "box": {
     "maxclass": "panel",
     "numinlets": 1,
     "numoutlets": 0,
     "background": 1,
     "bgcolor": [
      0.25,
      0.22,
      0.2,
      1.0
     ],
     "rounded": 8,
     "border": 0,
     "patching_rect": [
      10,
      840,
      1420,
      230
     ],
     "id": "obj-231",
     "presentation": 1,
     "presentation_rect": [
      10,
      840,
      1420,
      230
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "5. Reverb rooms (OSC)",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 13,
     "patching_rect": [
      20,
      846,
      400,
      23
     ],
     "fontface": 1,
     "id": "obj-232",
     "presentation": 1,
     "presentation_rect": [
      20,
      846,
      400,
      23
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "Room 1",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 12,
     "patching_rect": [
      20,
      876,
      80,
      22
     ],
     "fontface": 1,
     "id": "obj-233",
     "presentation": 1,
     "presentation_rect": [
      20,
      876,
      80,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "decay s",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      20,
      904,
      95,
      20
     ],
     "id": "obj-234",
     "presentation": 1,
     "presentation_rect": [
      20,
      904,
      95,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "flonum",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      115,
      902,
      60,
      22
     ],
     "format": 6,
     "minimum": 0.1,
     "maximum": 30,
     "id": "obj-235",
     "presentation": 1,
     "presentation_rect": [
      115,
      902,
      60,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess set 2.2",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      700,
      1100,
      126,
      22
     ],
     "id": "obj-236"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/room/1/decay $1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      700,
      1125,
      166,
      22
     ],
     "id": "obj-237"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "tail level dB",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      20,
      930,
      95,
      20
     ],
     "id": "obj-238",
     "presentation": 1,
     "presentation_rect": [
      20,
      930,
      95,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "flonum",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      115,
      928,
      60,
      22
     ],
     "format": 6,
     "minimum": -90,
     "maximum": 12,
     "id": "obj-239",
     "presentation": 1,
     "presentation_rect": [
      115,
      928,
      60,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess set 0",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      700,
      1150,
      112,
      22
     ],
     "id": "obj-240"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/room/1/level $1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      700,
      1175,
      166,
      22
     ],
     "id": "obj-241"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "early level dB",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      20,
      956,
      95,
      20
     ],
     "id": "obj-242",
     "presentation": 1,
     "presentation_rect": [
      20,
      956,
      95,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "flonum",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      115,
      954,
      60,
      22
     ],
     "format": 6,
     "minimum": -90,
     "maximum": 12,
     "id": "obj-243",
     "presentation": 1,
     "presentation_rect": [
      115,
      954,
      60,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess set 0",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      700,
      1200,
      112,
      22
     ],
     "id": "obj-244"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/room/1/early $1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      700,
      1225,
      166,
      22
     ],
     "id": "obj-245"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "pre-delay ms",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      20,
      982,
      95,
      20
     ],
     "id": "obj-246",
     "presentation": 1,
     "presentation_rect": [
      20,
      982,
      95,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "flonum",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      115,
      980,
      60,
      22
     ],
     "format": 6,
     "minimum": 0,
     "maximum": 500,
     "id": "obj-247",
     "presentation": 1,
     "presentation_rect": [
      115,
      980,
      60,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess set 15",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      700,
      1250,
      119,
      22
     ],
     "id": "obj-248"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/room/1/predelay $1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      700,
      1275,
      187,
      22
     ],
     "id": "obj-249"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "absorption 0-1",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      20,
      1008,
      95,
      20
     ],
     "id": "obj-250",
     "presentation": 1,
     "presentation_rect": [
      20,
      1008,
      95,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "flonum",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      115,
      1006,
      60,
      22
     ],
     "format": 6,
     "minimum": 0,
     "maximum": 1,
     "id": "obj-251",
     "presentation": 1,
     "presentation_rect": [
      115,
      1006,
      60,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess set 0.25",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      700,
      1300,
      133,
      22
     ],
     "id": "obj-252"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/room/1/absorption $1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      700,
      1325,
      201,
      22
     ],
     "id": "obj-253"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "mute",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      20,
      1034,
      95,
      20
     ],
     "id": "obj-254",
     "presentation": 1,
     "presentation_rect": [
      20,
      1034,
      95,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "toggle",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "int"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      115,
      1032,
      22,
      22
     ],
     "id": "obj-255",
     "presentation": 1,
     "presentation_rect": [
      115,
      1032,
      22,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/room/1/mute $1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      700,
      1350,
      159,
      22
     ],
     "id": "obj-256"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "preset",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      210,
      904,
      60,
      20
     ],
     "id": "obj-257",
     "presentation": 1,
     "presentation_rect": [
      210,
      904,
      60,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/room/1/preset studio",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      210,
      926,
      100,
      22
     ],
     "id": "obj-258",
     "presentation": 1,
     "presentation_rect": [
      210,
      926,
      100,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/room/1/preset club",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      315,
      926,
      100,
      22
     ],
     "id": "obj-259",
     "presentation": 1,
     "presentation_rect": [
      315,
      926,
      100,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/room/1/preset theatre",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      210,
      952,
      100,
      22
     ],
     "id": "obj-260",
     "presentation": 1,
     "presentation_rect": [
      210,
      952,
      100,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/room/1/preset hall",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      315,
      952,
      100,
      22
     ],
     "id": "obj-261",
     "presentation": 1,
     "presentation_rect": [
      315,
      952,
      100,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/room/1/preset arena",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      210,
      978,
      100,
      22
     ],
     "id": "obj-262",
     "presentation": 1,
     "presentation_rect": [
      210,
      978,
      100,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/room/1/preset cathedral",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      315,
      978,
      100,
      22
     ],
     "id": "obj-263",
     "presentation": 1,
     "presentation_rect": [
      315,
      978,
      100,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "Room 2",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 12,
     "patching_rect": [
      440,
      876,
      80,
      22
     ],
     "fontface": 1,
     "id": "obj-264",
     "presentation": 1,
     "presentation_rect": [
      440,
      876,
      80,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "decay s",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      440,
      904,
      95,
      20
     ],
     "id": "obj-265",
     "presentation": 1,
     "presentation_rect": [
      440,
      904,
      95,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "flonum",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      535,
      902,
      60,
      22
     ],
     "format": 6,
     "minimum": 0.1,
     "maximum": 30,
     "id": "obj-266",
     "presentation": 1,
     "presentation_rect": [
      535,
      902,
      60,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess set 2.2",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      960,
      1100,
      126,
      22
     ],
     "id": "obj-267"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/room/2/decay $1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      960,
      1125,
      166,
      22
     ],
     "id": "obj-268"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "tail level dB",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      440,
      930,
      95,
      20
     ],
     "id": "obj-269",
     "presentation": 1,
     "presentation_rect": [
      440,
      930,
      95,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "flonum",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      535,
      928,
      60,
      22
     ],
     "format": 6,
     "minimum": -90,
     "maximum": 12,
     "id": "obj-270",
     "presentation": 1,
     "presentation_rect": [
      535,
      928,
      60,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess set 0",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      960,
      1150,
      112,
      22
     ],
     "id": "obj-271"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/room/2/level $1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      960,
      1175,
      166,
      22
     ],
     "id": "obj-272"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "early level dB",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      440,
      956,
      95,
      20
     ],
     "id": "obj-273",
     "presentation": 1,
     "presentation_rect": [
      440,
      956,
      95,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "flonum",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      535,
      954,
      60,
      22
     ],
     "format": 6,
     "minimum": -90,
     "maximum": 12,
     "id": "obj-274",
     "presentation": 1,
     "presentation_rect": [
      535,
      954,
      60,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess set 0",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      960,
      1200,
      112,
      22
     ],
     "id": "obj-275"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/room/2/early $1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      960,
      1225,
      166,
      22
     ],
     "id": "obj-276"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "pre-delay ms",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      440,
      982,
      95,
      20
     ],
     "id": "obj-277",
     "presentation": 1,
     "presentation_rect": [
      440,
      982,
      95,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "flonum",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      535,
      980,
      60,
      22
     ],
     "format": 6,
     "minimum": 0,
     "maximum": 500,
     "id": "obj-278",
     "presentation": 1,
     "presentation_rect": [
      535,
      980,
      60,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess set 15",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      960,
      1250,
      119,
      22
     ],
     "id": "obj-279"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/room/2/predelay $1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      960,
      1275,
      187,
      22
     ],
     "id": "obj-280"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "absorption 0-1",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      440,
      1008,
      95,
      20
     ],
     "id": "obj-281",
     "presentation": 1,
     "presentation_rect": [
      440,
      1008,
      95,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "flonum",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "bang"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      535,
      1006,
      60,
      22
     ],
     "format": 6,
     "minimum": 0,
     "maximum": 1,
     "id": "obj-282",
     "presentation": 1,
     "presentation_rect": [
      535,
      1006,
      60,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "newobj",
     "text": "loadmess set 0.25",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      960,
      1300,
      133,
      22
     ],
     "id": "obj-283"
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/room/2/absorption $1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      960,
      1325,
      201,
      22
     ],
     "id": "obj-284"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "mute",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      440,
      1034,
      95,
      20
     ],
     "id": "obj-285",
     "presentation": 1,
     "presentation_rect": [
      440,
      1034,
      95,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "toggle",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "int"
     ],
     "parameter_enable": 0,
     "patching_rect": [
      535,
      1032,
      22,
      22
     ],
     "id": "obj-286",
     "presentation": 1,
     "presentation_rect": [
      535,
      1032,
      22,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/room/2/mute $1",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      960,
      1350,
      159,
      22
     ],
     "id": "obj-287"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "preset",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      630,
      904,
      60,
      20
     ],
     "id": "obj-288",
     "presentation": 1,
     "presentation_rect": [
      630,
      904,
      60,
      20
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/room/2/preset studio",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      630,
      926,
      100,
      22
     ],
     "id": "obj-289",
     "presentation": 1,
     "presentation_rect": [
      630,
      926,
      100,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/room/2/preset club",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      735,
      926,
      100,
      22
     ],
     "id": "obj-290",
     "presentation": 1,
     "presentation_rect": [
      735,
      926,
      100,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/room/2/preset theatre",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      630,
      952,
      100,
      22
     ],
     "id": "obj-291",
     "presentation": 1,
     "presentation_rect": [
      630,
      952,
      100,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/room/2/preset hall",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      735,
      952,
      100,
      22
     ],
     "id": "obj-292",
     "presentation": 1,
     "presentation_rect": [
      735,
      952,
      100,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/room/2/preset arena",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      630,
      978,
      100,
      22
     ],
     "id": "obj-293",
     "presentation": 1,
     "presentation_rect": [
      630,
      978,
      100,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "message",
     "text": "/feral/room/2/preset cathedral",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      735,
      978,
      100,
      22
     ],
     "id": "obj-294",
     "presentation": 1,
     "presentation_rect": [
      735,
      978,
      100,
      22
     ]
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "A preset sets the room's size, decay, walls and pre-delay at once; the numbers change one thing (they start at the hall preset's values, not the show's). Rooms by number, as the app shows them.",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      860,
      876,
      400,
      62
     ],
     "linecount": 4,
     "id": "obj-295",
     "presentation": 1,
     "presentation_rect": [
      860,
      876,
      400,
      62
     ]
    }
   }
  ],
  "lines": [
   {
    "patchline": {
     "source": [
      "obj-11",
      0
     ],
     "destination": [
      "obj-10",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-13",
      0
     ],
     "destination": [
      "obj-16",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-14",
      0
     ],
     "destination": [
      "obj-16",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-17",
      0
     ],
     "destination": [
      "obj-16",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-22",
      0
     ],
     "destination": [
      "obj-21",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-24",
      0
     ],
     "destination": [
      "obj-23",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-27",
      0
     ],
     "destination": [
      "obj-26",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-30",
      0
     ],
     "destination": [
      "obj-29",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-26",
      0
     ],
     "destination": [
      "obj-32",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-10",
      0
     ],
     "destination": [
      "obj-33",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-23",
      0
     ],
     "destination": [
      "obj-34",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-31",
      0
     ],
     "destination": [
      "obj-34",
      1
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-32",
      0
     ],
     "destination": [
      "obj-34",
      2
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-33",
      0
     ],
     "destination": [
      "obj-34",
      3
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-16",
      0
     ],
     "destination": [
      "obj-34",
      4
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-16",
      1
     ],
     "destination": [
      "obj-34",
      5
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-29",
      0
     ],
     "destination": [
      "obj-35",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-35",
      0
     ],
     "destination": [
      "obj-36",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-36",
      0
     ],
     "destination": [
      "obj-37",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-34",
      0
     ],
     "destination": [
      "obj-38",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-37",
      0
     ],
     "destination": [
      "obj-38",
      1
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-38",
      0
     ],
     "destination": [
      "obj-39",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-21",
      0
     ],
     "destination": [
      "obj-40",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-38",
      0
     ],
     "destination": [
      "obj-40",
      1
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      0
     ],
     "destination": [
      "obj-18",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      1
     ],
     "destination": [
      "obj-18",
      1
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      2
     ],
     "destination": [
      "obj-18",
      2
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      3
     ],
     "destination": [
      "obj-18",
      3
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      4
     ],
     "destination": [
      "obj-18",
      4
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      5
     ],
     "destination": [
      "obj-18",
      5
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      6
     ],
     "destination": [
      "obj-18",
      6
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      7
     ],
     "destination": [
      "obj-18",
      7
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      8
     ],
     "destination": [
      "obj-18",
      8
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      9
     ],
     "destination": [
      "obj-18",
      9
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      10
     ],
     "destination": [
      "obj-18",
      10
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      11
     ],
     "destination": [
      "obj-18",
      11
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      12
     ],
     "destination": [
      "obj-18",
      12
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      13
     ],
     "destination": [
      "obj-18",
      13
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      14
     ],
     "destination": [
      "obj-18",
      14
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      15
     ],
     "destination": [
      "obj-18",
      15
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      16
     ],
     "destination": [
      "obj-18",
      16
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      17
     ],
     "destination": [
      "obj-18",
      17
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      18
     ],
     "destination": [
      "obj-18",
      18
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      19
     ],
     "destination": [
      "obj-18",
      19
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      20
     ],
     "destination": [
      "obj-18",
      20
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      21
     ],
     "destination": [
      "obj-18",
      21
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      22
     ],
     "destination": [
      "obj-18",
      22
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      23
     ],
     "destination": [
      "obj-18",
      23
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      24
     ],
     "destination": [
      "obj-18",
      24
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      25
     ],
     "destination": [
      "obj-18",
      25
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      26
     ],
     "destination": [
      "obj-18",
      26
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      27
     ],
     "destination": [
      "obj-18",
      27
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      28
     ],
     "destination": [
      "obj-18",
      28
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      29
     ],
     "destination": [
      "obj-18",
      29
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      30
     ],
     "destination": [
      "obj-18",
      30
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      31
     ],
     "destination": [
      "obj-18",
      31
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-44",
      0
     ],
     "destination": [
      "obj-43",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-46",
      0
     ],
     "destination": [
      "obj-45",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-49",
      0
     ],
     "destination": [
      "obj-48",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-52",
      0
     ],
     "destination": [
      "obj-51",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-48",
      0
     ],
     "destination": [
      "obj-54",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-10",
      0
     ],
     "destination": [
      "obj-55",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-45",
      0
     ],
     "destination": [
      "obj-56",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-53",
      0
     ],
     "destination": [
      "obj-56",
      1
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-54",
      0
     ],
     "destination": [
      "obj-56",
      2
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-55",
      0
     ],
     "destination": [
      "obj-56",
      3
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-16",
      0
     ],
     "destination": [
      "obj-56",
      4
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-16",
      1
     ],
     "destination": [
      "obj-56",
      5
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-51",
      0
     ],
     "destination": [
      "obj-57",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-57",
      0
     ],
     "destination": [
      "obj-58",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-58",
      0
     ],
     "destination": [
      "obj-59",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-56",
      0
     ],
     "destination": [
      "obj-60",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-59",
      0
     ],
     "destination": [
      "obj-60",
      1
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-60",
      0
     ],
     "destination": [
      "obj-61",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-43",
      0
     ],
     "destination": [
      "obj-62",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-60",
      0
     ],
     "destination": [
      "obj-62",
      1
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      0
     ],
     "destination": [
      "obj-18",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      1
     ],
     "destination": [
      "obj-18",
      1
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      2
     ],
     "destination": [
      "obj-18",
      2
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      3
     ],
     "destination": [
      "obj-18",
      3
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      4
     ],
     "destination": [
      "obj-18",
      4
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      5
     ],
     "destination": [
      "obj-18",
      5
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      6
     ],
     "destination": [
      "obj-18",
      6
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      7
     ],
     "destination": [
      "obj-18",
      7
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      8
     ],
     "destination": [
      "obj-18",
      8
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      9
     ],
     "destination": [
      "obj-18",
      9
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      10
     ],
     "destination": [
      "obj-18",
      10
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      11
     ],
     "destination": [
      "obj-18",
      11
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      12
     ],
     "destination": [
      "obj-18",
      12
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      13
     ],
     "destination": [
      "obj-18",
      13
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      14
     ],
     "destination": [
      "obj-18",
      14
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      15
     ],
     "destination": [
      "obj-18",
      15
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      16
     ],
     "destination": [
      "obj-18",
      16
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      17
     ],
     "destination": [
      "obj-18",
      17
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      18
     ],
     "destination": [
      "obj-18",
      18
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      19
     ],
     "destination": [
      "obj-18",
      19
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      20
     ],
     "destination": [
      "obj-18",
      20
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      21
     ],
     "destination": [
      "obj-18",
      21
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      22
     ],
     "destination": [
      "obj-18",
      22
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      23
     ],
     "destination": [
      "obj-18",
      23
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      24
     ],
     "destination": [
      "obj-18",
      24
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      25
     ],
     "destination": [
      "obj-18",
      25
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      26
     ],
     "destination": [
      "obj-18",
      26
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      27
     ],
     "destination": [
      "obj-18",
      27
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      28
     ],
     "destination": [
      "obj-18",
      28
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      29
     ],
     "destination": [
      "obj-18",
      29
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      30
     ],
     "destination": [
      "obj-18",
      30
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      31
     ],
     "destination": [
      "obj-18",
      31
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-67",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-2",
      0
     ],
     "destination": [
      "obj-67",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-67",
      3
     ],
     "destination": [
      "obj-69",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-69",
      0
     ],
     "destination": [
      "obj-70",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-70",
      0
     ],
     "destination": [
      "obj-67",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-67",
      2
     ],
     "destination": [
      "obj-72",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-72",
      0
     ],
     "destination": [
      "obj-73",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-73",
      0
     ],
     "destination": [
      "obj-67",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-75",
      0
     ],
     "destination": [
      "obj-76",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-76",
      0
     ],
     "destination": [
      "obj-67",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-78",
      0
     ],
     "destination": [
      "obj-79",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-79",
      0
     ],
     "destination": [
      "obj-67",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-80",
      0
     ],
     "destination": [
      "obj-78",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-82",
      0
     ],
     "destination": [
      "obj-83",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-83",
      0
     ],
     "destination": [
      "obj-67",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-84",
      0
     ],
     "destination": [
      "obj-82",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-85",
      0
     ],
     "destination": [
      "obj-67",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-87",
      0
     ],
     "destination": [
      "obj-89",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-89",
      0
     ],
     "destination": [
      "obj-67",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-91",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-92",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-93",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-94",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-96",
      0
     ],
     "destination": [
      "obj-95",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-95",
      0
     ],
     "destination": [
      "obj-94",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-67",
      1
     ],
     "destination": [
      "obj-97",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-104",
      0
     ],
     "destination": [
      "obj-103",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-103",
      0
     ],
     "destination": [
      "obj-105",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-105",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-107",
      0
     ],
     "destination": [
      "obj-108",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-108",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-110",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-111",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-112",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-115",
      0
     ],
     "destination": [
      "obj-114",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-114",
      0
     ],
     "destination": [
      "obj-116",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-116",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-118",
      0
     ],
     "destination": [
      "obj-119",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-120",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-119",
      0
     ],
     "destination": [
      "obj-120",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-121",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-119",
      1
     ],
     "destination": [
      "obj-121",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-122",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-126",
      0
     ],
     "destination": [
      "obj-125",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-125",
      0
     ],
     "destination": [
      "obj-127",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-127",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-129",
      0
     ],
     "destination": [
      "obj-130",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-130",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-132",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-133",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-134",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-137",
      0
     ],
     "destination": [
      "obj-136",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-136",
      0
     ],
     "destination": [
      "obj-138",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-138",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-140",
      0
     ],
     "destination": [
      "obj-141",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-142",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      0
     ],
     "destination": [
      "obj-142",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-143",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      1
     ],
     "destination": [
      "obj-143",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-144",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      0
     ],
     "destination": [
      "obj-150",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      1
     ],
     "destination": [
      "obj-152",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      2
     ],
     "destination": [
      "obj-154",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      3
     ],
     "destination": [
      "obj-156",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      4
     ],
     "destination": [
      "obj-158",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      5
     ],
     "destination": [
      "obj-160",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      6
     ],
     "destination": [
      "obj-162",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      7
     ],
     "destination": [
      "obj-164",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      8
     ],
     "destination": [
      "obj-166",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      9
     ],
     "destination": [
      "obj-168",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      10
     ],
     "destination": [
      "obj-170",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      11
     ],
     "destination": [
      "obj-172",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      12
     ],
     "destination": [
      "obj-174",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      13
     ],
     "destination": [
      "obj-176",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      14
     ],
     "destination": [
      "obj-178",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      15
     ],
     "destination": [
      "obj-180",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      16
     ],
     "destination": [
      "obj-182",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      17
     ],
     "destination": [
      "obj-184",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      18
     ],
     "destination": [
      "obj-186",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      19
     ],
     "destination": [
      "obj-188",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      20
     ],
     "destination": [
      "obj-190",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      21
     ],
     "destination": [
      "obj-192",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      22
     ],
     "destination": [
      "obj-194",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      23
     ],
     "destination": [
      "obj-196",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      24
     ],
     "destination": [
      "obj-198",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      25
     ],
     "destination": [
      "obj-200",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      26
     ],
     "destination": [
      "obj-202",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      27
     ],
     "destination": [
      "obj-204",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-209",
      0
     ],
     "destination": [
      "obj-208",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-208",
      0
     ],
     "destination": [
      "obj-210",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-210",
      0
     ],
     "destination": [
      "obj-211",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-210",
      0
     ],
     "destination": [
      "obj-212",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      26
     ],
     "destination": [
      "obj-211",
      1
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      27
     ],
     "destination": [
      "obj-212",
      1
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      0
     ],
     "destination": [
      "obj-211",
      2
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      0
     ],
     "destination": [
      "obj-212",
      2
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      1
     ],
     "destination": [
      "obj-211",
      3
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      1
     ],
     "destination": [
      "obj-212",
      3
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      2
     ],
     "destination": [
      "obj-211",
      4
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      2
     ],
     "destination": [
      "obj-212",
      4
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      3
     ],
     "destination": [
      "obj-211",
      5
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      3
     ],
     "destination": [
      "obj-212",
      5
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      4
     ],
     "destination": [
      "obj-211",
      6
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      4
     ],
     "destination": [
      "obj-212",
      6
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      5
     ],
     "destination": [
      "obj-211",
      7
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      5
     ],
     "destination": [
      "obj-212",
      7
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      6
     ],
     "destination": [
      "obj-211",
      8
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      6
     ],
     "destination": [
      "obj-212",
      8
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      7
     ],
     "destination": [
      "obj-211",
      9
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      7
     ],
     "destination": [
      "obj-212",
      9
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      8
     ],
     "destination": [
      "obj-211",
      10
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      8
     ],
     "destination": [
      "obj-212",
      10
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      9
     ],
     "destination": [
      "obj-211",
      11
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      9
     ],
     "destination": [
      "obj-212",
      11
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      10
     ],
     "destination": [
      "obj-211",
      12
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      10
     ],
     "destination": [
      "obj-212",
      12
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      11
     ],
     "destination": [
      "obj-211",
      13
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      11
     ],
     "destination": [
      "obj-212",
      13
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      12
     ],
     "destination": [
      "obj-211",
      14
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      12
     ],
     "destination": [
      "obj-212",
      14
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      13
     ],
     "destination": [
      "obj-211",
      15
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      13
     ],
     "destination": [
      "obj-212",
      15
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      14
     ],
     "destination": [
      "obj-211",
      16
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      14
     ],
     "destination": [
      "obj-212",
      16
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      15
     ],
     "destination": [
      "obj-211",
      17
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      15
     ],
     "destination": [
      "obj-212",
      17
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      16
     ],
     "destination": [
      "obj-211",
      18
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      16
     ],
     "destination": [
      "obj-212",
      18
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      17
     ],
     "destination": [
      "obj-211",
      19
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      17
     ],
     "destination": [
      "obj-212",
      19
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      18
     ],
     "destination": [
      "obj-211",
      20
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      18
     ],
     "destination": [
      "obj-212",
      20
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      19
     ],
     "destination": [
      "obj-211",
      21
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      19
     ],
     "destination": [
      "obj-212",
      21
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      20
     ],
     "destination": [
      "obj-211",
      22
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      20
     ],
     "destination": [
      "obj-212",
      22
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      21
     ],
     "destination": [
      "obj-211",
      23
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      21
     ],
     "destination": [
      "obj-212",
      23
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      22
     ],
     "destination": [
      "obj-211",
      24
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      22
     ],
     "destination": [
      "obj-212",
      24
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      23
     ],
     "destination": [
      "obj-211",
      25
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      23
     ],
     "destination": [
      "obj-212",
      25
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      24
     ],
     "destination": [
      "obj-211",
      26
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      24
     ],
     "destination": [
      "obj-212",
      26
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      25
     ],
     "destination": [
      "obj-211",
      27
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-149",
      25
     ],
     "destination": [
      "obj-212",
      27
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-215",
      0
     ],
     "destination": [
      "obj-214",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-214",
      0
     ],
     "destination": [
      "obj-216",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-216",
      0
     ],
     "destination": [
      "obj-217",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-217",
      0
     ],
     "destination": [
      "obj-218",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-211",
      0
     ],
     "destination": [
      "obj-219",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-212",
      0
     ],
     "destination": [
      "obj-220",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-218",
      0
     ],
     "destination": [
      "obj-219",
      1
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-218",
      0
     ],
     "destination": [
      "obj-220",
      1
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-219",
      0
     ],
     "destination": [
      "obj-221",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-220",
      0
     ],
     "destination": [
      "obj-221",
      1
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-224",
      0
     ],
     "destination": [
      "obj-223",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-223",
      0
     ],
     "destination": [
      "obj-226",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-226",
      0
     ],
     "destination": [
      "obj-228",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-226",
      1
     ],
     "destination": [
      "obj-227",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-227",
      0
     ],
     "destination": [
      "obj-228",
      1
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-228",
      0
     ],
     "destination": [
      "obj-229",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-229",
      0
     ],
     "destination": [
      "obj-221",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-236",
      0
     ],
     "destination": [
      "obj-235",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-235",
      0
     ],
     "destination": [
      "obj-237",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-237",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-240",
      0
     ],
     "destination": [
      "obj-239",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-239",
      0
     ],
     "destination": [
      "obj-241",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-241",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-244",
      0
     ],
     "destination": [
      "obj-243",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-243",
      0
     ],
     "destination": [
      "obj-245",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-245",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-248",
      0
     ],
     "destination": [
      "obj-247",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-247",
      0
     ],
     "destination": [
      "obj-249",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-249",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-252",
      0
     ],
     "destination": [
      "obj-251",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-251",
      0
     ],
     "destination": [
      "obj-253",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-253",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-255",
      0
     ],
     "destination": [
      "obj-256",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-256",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-258",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-259",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-260",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-261",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-262",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-263",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-267",
      0
     ],
     "destination": [
      "obj-266",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-266",
      0
     ],
     "destination": [
      "obj-268",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-268",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-271",
      0
     ],
     "destination": [
      "obj-270",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-270",
      0
     ],
     "destination": [
      "obj-272",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-272",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-275",
      0
     ],
     "destination": [
      "obj-274",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-274",
      0
     ],
     "destination": [
      "obj-276",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-276",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-279",
      0
     ],
     "destination": [
      "obj-278",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-278",
      0
     ],
     "destination": [
      "obj-280",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-280",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-283",
      0
     ],
     "destination": [
      "obj-282",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-282",
      0
     ],
     "destination": [
      "obj-284",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-284",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-286",
      0
     ],
     "destination": [
      "obj-287",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-287",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-289",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-290",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-291",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-292",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-293",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-294",
      0
     ],
     "destination": [
      "obj-1",
      0
     ]
    }
   }
  ]
 }
}