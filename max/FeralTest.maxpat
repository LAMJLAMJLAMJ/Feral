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
     "text": "1. Test sources into Feral inputs 1 and 2",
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
     "text": "dac~ 1 2",
     "numinlets": 2,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      20,
      860,
      120,
      22
     ],
     "id": "obj-18"
    }
   },
   {
    "box": {
     "maxclass": "comment",
     "text": "Input 1 = source 1",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 12,
     "patching_rect": [
      20,
      170,
      180,
      22
     ],
     "fontface": 1,
     "id": "obj-19",
     "presentation": 1,
     "presentation_rect": [
      20,
      170,
      180,
      22
     ]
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
     "id": "obj-20",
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
     "id": "obj-21"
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
     "id": "obj-22",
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
     "id": "obj-23",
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
     "id": "obj-24"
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
     "id": "obj-25",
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
     "id": "obj-26",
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
     "id": "obj-27"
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
     "id": "obj-28"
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
     "id": "obj-29"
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
     "id": "obj-30"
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
     "id": "obj-31"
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
     "id": "obj-32"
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
     "id": "obj-33"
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
     "id": "obj-34"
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
     "id": "obj-35"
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
     "id": "obj-36",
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
     "maxclass": "comment",
     "text": "Input 2 = source 2",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 12,
     "patching_rect": [
      220,
      170,
      180,
      22
     ],
     "fontface": 1,
     "id": "obj-37",
     "presentation": 1,
     "presentation_rect": [
      220,
      170,
      180,
      22
     ]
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
     "id": "obj-38",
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
     "id": "obj-39"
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
     "id": "obj-40",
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
     "id": "obj-41",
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
     "id": "obj-42"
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
     "id": "obj-43",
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
     "id": "obj-44",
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
     "id": "obj-45"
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
     "id": "obj-46"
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
     "id": "obj-47"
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
     "id": "obj-48"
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
     "id": "obj-49"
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
     "id": "obj-50"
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
     "id": "obj-51"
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
     "id": "obj-52"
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
     "id": "obj-53"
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
     "id": "obj-54",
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
     "maxclass": "comment",
     "text": "Pick a signal per input. Feral's inputs are not limited, so keep the level low. Max must play nothing else on channels 33-60 (BlackHole would add it into the meters).",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 11,
     "patching_rect": [
      20,
      300,
      390,
      48
     ],
     "linecount": 3,
     "id": "obj-55",
     "presentation": 1,
     "presentation_rect": [
      20,
      300,
      390,
      48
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
      350,
      390,
      20
     ],
     "id": "obj-56",
     "presentation": 1,
     "presentation_rect": [
      20,
      350,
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
     "id": "obj-57",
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
     "id": "obj-58",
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
     "id": "obj-59",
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
     "id": "obj-60",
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
     "id": "obj-61",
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
     "id": "obj-62"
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
     "id": "obj-63",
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
     "id": "obj-64",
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
     "id": "obj-65"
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
     "id": "obj-66",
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
     "id": "obj-67",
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
     "id": "obj-68"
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
     "id": "obj-69",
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
     "id": "obj-70",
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
     "id": "obj-71"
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
     "id": "obj-72"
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
     "id": "obj-73",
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
     "id": "obj-74",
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
     "id": "obj-75"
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
     "id": "obj-76"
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
     "id": "obj-77",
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
     "id": "obj-78",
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
     "id": "obj-79",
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
     "text": "Drop a .feralshow on the box above to draw its speakers (stage-test until then)",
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
     "id": "obj-80",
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
     "id": "obj-81"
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
     "id": "obj-82",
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
     "id": "obj-83",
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
     "id": "obj-84",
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
     "id": "obj-85",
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
     "id": "obj-86",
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
     "id": "obj-87"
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
     "id": "obj-88"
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
     "id": "obj-89",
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
     "text": "The line above shows the current cue. Subscribe (done when the patch opens; again after an engine restart) makes the engine send source moves and the cue to port 9300. Ping answers and errors show in Feral's Window > Control monitor.",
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
     "id": "obj-90",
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
     "id": "obj-91",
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
     "id": "obj-92",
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
     "id": "obj-93",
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
     "id": "obj-94",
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
     "id": "obj-95",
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
     "id": "obj-96"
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
     "id": "obj-97"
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
     "id": "obj-98",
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
     "id": "obj-99",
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
     "id": "obj-100"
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
     "id": "obj-101",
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
     "id": "obj-102",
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
     "id": "obj-103",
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
     "id": "obj-104",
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
     "id": "obj-105",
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
     "id": "obj-106",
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
     "id": "obj-107"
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
     "id": "obj-108"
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
     "id": "obj-109",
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
     "id": "obj-110",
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
     "id": "obj-111"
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
     "id": "obj-112"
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
     "id": "obj-113"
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
     "id": "obj-114",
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
     "id": "obj-115",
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
     "id": "obj-116",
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
     "id": "obj-117",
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
     "id": "obj-118"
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
     "id": "obj-119"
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
     "id": "obj-120",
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
     "id": "obj-121",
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
     "id": "obj-122"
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
     "id": "obj-123",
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
     "id": "obj-124",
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
     "id": "obj-125",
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
     "id": "obj-126",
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
     "id": "obj-127",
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
     "id": "obj-128",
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
     "id": "obj-129"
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
     "id": "obj-130"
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
     "id": "obj-131",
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
     "id": "obj-132",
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
     "id": "obj-133"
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
     "id": "obj-134"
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
     "id": "obj-135"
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
     "id": "obj-136",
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
     "id": "obj-137",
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
     "id": "obj-138",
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
     "id": "obj-139",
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
     "text": "4. Feral's 26 outputs (BlackHole 33-58) and the binaural monitor (59-60)",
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
     "id": "obj-140",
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
     "id": "obj-141"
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
     "id": "obj-142",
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
     "id": "obj-143",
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
     "maxclass": "comment",
     "text": "Main 1",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      20,
      762,
      40,
      18
     ],
     "id": "obj-144",
     "presentation": 1,
     "presentation_rect": [
      20,
      762,
      40,
      18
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
     "id": "obj-145",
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
     "id": "obj-146",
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
     "maxclass": "comment",
     "text": "Main 2",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      60,
      762,
      40,
      18
     ],
     "id": "obj-147",
     "presentation": 1,
     "presentation_rect": [
      60,
      762,
      40,
      18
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
     "id": "obj-148",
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
     "id": "obj-149",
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
     "maxclass": "comment",
     "text": "Main 3",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      100,
      762,
      40,
      18
     ],
     "id": "obj-150",
     "presentation": 1,
     "presentation_rect": [
      100,
      762,
      40,
      18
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
     "id": "obj-151",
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
     "id": "obj-152",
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
     "maxclass": "comment",
     "text": "Main 4",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      140,
      762,
      40,
      18
     ],
     "id": "obj-153",
     "presentation": 1,
     "presentation_rect": [
      140,
      762,
      40,
      18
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
     "id": "obj-154",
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
     "id": "obj-155",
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
     "maxclass": "comment",
     "text": "Main 5",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      180,
      762,
      40,
      18
     ],
     "id": "obj-156",
     "presentation": 1,
     "presentation_rect": [
      180,
      762,
      40,
      18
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
     "id": "obj-157",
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
     "id": "obj-158",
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
     "maxclass": "comment",
     "text": "Main 6",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      220,
      762,
      40,
      18
     ],
     "id": "obj-159",
     "presentation": 1,
     "presentation_rect": [
      220,
      762,
      40,
      18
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
     "id": "obj-160",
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
     "id": "obj-161",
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
     "maxclass": "comment",
     "text": "Main 7",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      260,
      762,
      40,
      18
     ],
     "id": "obj-162",
     "presentation": 1,
     "presentation_rect": [
      260,
      762,
      40,
      18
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
     "id": "obj-163",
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
     "id": "obj-164",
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
     "maxclass": "comment",
     "text": "Main 8",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      300,
      762,
      40,
      18
     ],
     "id": "obj-165",
     "presentation": 1,
     "presentation_rect": [
      300,
      762,
      40,
      18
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
     "maxclass": "comment",
     "text": "Fill 1",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      340,
      762,
      40,
      18
     ],
     "id": "obj-168",
     "presentation": 1,
     "presentation_rect": [
      340,
      762,
      40,
      18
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
     "id": "obj-169",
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
     "id": "obj-170",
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
     "maxclass": "comment",
     "text": "Fill 2",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      380,
      762,
      40,
      18
     ],
     "id": "obj-171",
     "presentation": 1,
     "presentation_rect": [
      380,
      762,
      40,
      18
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
     "id": "obj-172",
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
     "id": "obj-173",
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
     "maxclass": "comment",
     "text": "Fill 3",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      420,
      762,
      40,
      18
     ],
     "id": "obj-174",
     "presentation": 1,
     "presentation_rect": [
      420,
      762,
      40,
      18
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
     "id": "obj-175",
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
     "id": "obj-176",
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
     "maxclass": "comment",
     "text": "Fill 4",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      460,
      762,
      40,
      18
     ],
     "id": "obj-177",
     "presentation": 1,
     "presentation_rect": [
      460,
      762,
      40,
      18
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
     "id": "obj-178",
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
     "id": "obj-179",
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
     "maxclass": "comment",
     "text": "Delay 1",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      500,
      762,
      40,
      18
     ],
     "id": "obj-180",
     "presentation": 1,
     "presentation_rect": [
      500,
      762,
      40,
      18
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
     "id": "obj-181",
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
     "id": "obj-182",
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
     "maxclass": "comment",
     "text": "Delay 2",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      540,
      762,
      40,
      18
     ],
     "id": "obj-183",
     "presentation": 1,
     "presentation_rect": [
      540,
      762,
      40,
      18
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
     "id": "obj-184",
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
     "id": "obj-185",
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
     "maxclass": "comment",
     "text": "Delay 3",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      580,
      762,
      40,
      18
     ],
     "id": "obj-186",
     "presentation": 1,
     "presentation_rect": [
      580,
      762,
      40,
      18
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
     "id": "obj-187",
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
     "id": "obj-188",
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
     "maxclass": "comment",
     "text": "Delay 4",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      620,
      762,
      40,
      18
     ],
     "id": "obj-189",
     "presentation": 1,
     "presentation_rect": [
      620,
      762,
      40,
      18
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
     "id": "obj-190",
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
     "id": "obj-191",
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
     "maxclass": "comment",
     "text": "OH 1",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      660,
      762,
      40,
      18
     ],
     "id": "obj-192",
     "presentation": 1,
     "presentation_rect": [
      660,
      762,
      40,
      18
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
     "id": "obj-193",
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
     "id": "obj-194",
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
     "maxclass": "comment",
     "text": "OH 2",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      700,
      762,
      40,
      18
     ],
     "id": "obj-195",
     "presentation": 1,
     "presentation_rect": [
      700,
      762,
      40,
      18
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
     "id": "obj-196",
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
     "id": "obj-197",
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
     "maxclass": "comment",
     "text": "OH 3",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      740,
      762,
      40,
      18
     ],
     "id": "obj-198",
     "presentation": 1,
     "presentation_rect": [
      740,
      762,
      40,
      18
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
     "id": "obj-199",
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
     "id": "obj-200",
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
     "maxclass": "comment",
     "text": "OH 4",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      780,
      762,
      40,
      18
     ],
     "id": "obj-201",
     "presentation": 1,
     "presentation_rect": [
      780,
      762,
      40,
      18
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
     "id": "obj-202",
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
     "id": "obj-203",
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
     "maxclass": "comment",
     "text": "OH 5",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      820,
      762,
      40,
      18
     ],
     "id": "obj-204",
     "presentation": 1,
     "presentation_rect": [
      820,
      762,
      40,
      18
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
     "id": "obj-205",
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
     "id": "obj-206",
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
     "maxclass": "comment",
     "text": "OH 6",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      860,
      762,
      40,
      18
     ],
     "id": "obj-207",
     "presentation": 1,
     "presentation_rect": [
      860,
      762,
      40,
      18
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
     "id": "obj-208",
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
     "id": "obj-209",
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
     "maxclass": "comment",
     "text": "OH 7",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      900,
      762,
      40,
      18
     ],
     "id": "obj-210",
     "presentation": 1,
     "presentation_rect": [
      900,
      762,
      40,
      18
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
     "id": "obj-211",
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
     "id": "obj-212",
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
     "maxclass": "comment",
     "text": "OH 8",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      940,
      762,
      40,
      18
     ],
     "id": "obj-213",
     "presentation": 1,
     "presentation_rect": [
      940,
      762,
      40,
      18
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
     "id": "obj-214",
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
     "id": "obj-215",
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
     "maxclass": "comment",
     "text": "Sub L",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      980,
      762,
      40,
      18
     ],
     "id": "obj-216",
     "presentation": 1,
     "presentation_rect": [
      980,
      762,
      40,
      18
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
     "id": "obj-217",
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
     "id": "obj-218",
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
     "maxclass": "comment",
     "text": "Sub R",
     "numinlets": 1,
     "numoutlets": 0,
     "fontsize": 9,
     "patching_rect": [
      1020,
      762,
      40,
      18
     ],
     "id": "obj-219",
     "presentation": 1,
     "presentation_rect": [
      1020,
      762,
      40,
      18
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
     "id": "obj-220",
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
     "id": "obj-221",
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
     "id": "obj-222",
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
     "id": "obj-223",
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
     "id": "obj-224",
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
     "id": "obj-225",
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
      "Output 1  Main 1",
      ",",
      "Output 2  Main 2",
      ",",
      "Output 3  Main 3",
      ",",
      "Output 4  Main 4",
      ",",
      "Output 5  Main 5",
      ",",
      "Output 6  Main 6",
      ",",
      "Output 7  Main 7",
      ",",
      "Output 8  Main 8",
      ",",
      "Output 9  Fill 1",
      ",",
      "Output 10  Fill 2",
      ",",
      "Output 11  Fill 3",
      ",",
      "Output 12  Fill 4",
      ",",
      "Output 13  Delay 1",
      ",",
      "Output 14  Delay 2",
      ",",
      "Output 15  Delay 3",
      ",",
      "Output 16  Delay 4",
      ",",
      "Output 17  OH 1",
      ",",
      "Output 18  OH 2",
      ",",
      "Output 19  OH 3",
      ",",
      "Output 20  OH 4",
      ",",
      "Output 21  OH 5",
      ",",
      "Output 22  OH 6",
      ",",
      "Output 23  OH 7",
      ",",
      "Output 24  OH 8",
      ",",
      "Output 25  Sub L",
      ",",
      "Output 26  Sub R"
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
     "id": "obj-226",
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
     "id": "obj-227"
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
     "id": "obj-228"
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
     "id": "obj-229"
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
     "id": "obj-230"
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
     "id": "obj-231",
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
     "id": "obj-232",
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
     "id": "obj-233"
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
     "id": "obj-234"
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
     "id": "obj-235"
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
     "id": "obj-236"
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
     "id": "obj-237"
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
     "id": "obj-238"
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
     "id": "obj-239"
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
     "id": "obj-240",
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
     "id": "obj-241",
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
     "id": "obj-242"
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
     "id": "obj-243",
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
     "id": "obj-244"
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
     "id": "obj-245"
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
     "id": "obj-246"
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
     "id": "obj-247"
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
     "id": "obj-248",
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
     "id": "obj-249",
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
     "id": "obj-250",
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
     "id": "obj-251",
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
     "id": "obj-252",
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
     "id": "obj-253",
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
     "id": "obj-254"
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
     "id": "obj-255"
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
     "id": "obj-256",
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
     "id": "obj-257",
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
     "id": "obj-258"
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
     "id": "obj-259"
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
     "id": "obj-260",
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
     "id": "obj-261",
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
     "id": "obj-262"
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
     "id": "obj-263"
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
     "id": "obj-264",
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
     "id": "obj-265",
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
     "id": "obj-266"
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
     "id": "obj-267"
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
     "id": "obj-268",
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
     "id": "obj-269",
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
     "id": "obj-270"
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
     "id": "obj-271"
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
     "id": "obj-272",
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
     "id": "obj-273",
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
     "id": "obj-274"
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
     "id": "obj-275",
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
     "id": "obj-276",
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
     "id": "obj-277",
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
     "id": "obj-278",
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
     "id": "obj-279",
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
     "id": "obj-280",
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
     "id": "obj-281",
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
     "id": "obj-282",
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
     "id": "obj-283",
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
     "id": "obj-284",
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
     "id": "obj-285"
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
     "id": "obj-286"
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
     "id": "obj-287",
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
     "id": "obj-288",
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
     "id": "obj-289"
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
     "id": "obj-290"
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
     "id": "obj-291",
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
     "id": "obj-292",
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
     "id": "obj-293"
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
     "id": "obj-294"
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
     "id": "obj-295",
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
     "id": "obj-296",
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
     "id": "obj-297"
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
     "id": "obj-298"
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
     "id": "obj-299",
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
     "id": "obj-300",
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
     "id": "obj-301"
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
     "id": "obj-302"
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
     "id": "obj-303",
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
     "id": "obj-304",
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
     "id": "obj-305"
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
     "id": "obj-306",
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
     "id": "obj-307",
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
     "id": "obj-308",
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
     "id": "obj-309",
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
     "id": "obj-310",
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
     "id": "obj-311",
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
     "id": "obj-312",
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
     "id": "obj-313",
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
      "obj-21",
      0
     ],
     "destination": [
      "obj-20",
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
      "obj-23",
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
      "obj-10",
      0
     ],
     "destination": [
      "obj-30",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-20",
      0
     ],
     "destination": [
      "obj-31",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-28",
      0
     ],
     "destination": [
      "obj-31",
      1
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
      "obj-31",
      2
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
      "obj-31",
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
      "obj-31",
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
      "obj-31",
      5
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
      "obj-32",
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
      "obj-33",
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
      "obj-35",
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
      "obj-35",
      1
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
      "obj-35",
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
      "obj-39",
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
      "obj-42",
      0
     ],
     "destination": [
      "obj-41",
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
      "obj-44",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-41",
      0
     ],
     "destination": [
      "obj-47",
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
      "obj-48",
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
      "obj-49",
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
      "obj-49",
      1
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-47",
      0
     ],
     "destination": [
      "obj-49",
      2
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
      "obj-49",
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
      "obj-49",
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
      "obj-49",
      5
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
      "obj-50",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-50",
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
      "obj-51",
      0
     ],
     "destination": [
      "obj-52",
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
      "obj-53",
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
      "obj-53",
      1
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
      "obj-54",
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
      "obj-18",
      1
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
      "obj-59",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-59",
      3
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
      "obj-61",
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
      "obj-62",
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
      "obj-59",
      2
     ],
     "destination": [
      "obj-64",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-64",
      0
     ],
     "destination": [
      "obj-65",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-65",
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
      "obj-67",
      0
     ],
     "destination": [
      "obj-68",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-68",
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
      "obj-70",
      0
     ],
     "destination": [
      "obj-71",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-71",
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
      "obj-72",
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
      "obj-74",
      0
     ],
     "destination": [
      "obj-75",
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
      "obj-59",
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
      "obj-74",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-77",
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
      "obj-79",
      0
     ],
     "destination": [
      "obj-81",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-81",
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
      "obj-83",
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
      "obj-84",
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
      "obj-85",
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
      "obj-86",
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
      "obj-88",
      0
     ],
     "destination": [
      "obj-87",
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
      "obj-86",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-59",
      1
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
      "obj-97",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-97",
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
      "obj-99",
      0
     ],
     "destination": [
      "obj-100",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-100",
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
      "obj-102",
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
      "obj-103",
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
      "obj-104",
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
      "obj-106",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-106",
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
      "obj-111",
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
      "obj-111",
      0
     ],
     "destination": [
      "obj-112",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-113",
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
      1
     ],
     "destination": [
      "obj-113",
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
      "obj-117",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-117",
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
      "obj-119",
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
      "obj-121",
      0
     ],
     "destination": [
      "obj-122",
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
      "obj-124",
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
      "obj-125",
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
      "obj-128",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-128",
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
      "obj-133",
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
      "obj-133",
      0
     ],
     "destination": [
      "obj-134",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-135",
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
      1
     ],
     "destination": [
      "obj-135",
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
      "obj-141",
      1
     ],
     "destination": [
      "obj-145",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      2
     ],
     "destination": [
      "obj-148",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      3
     ],
     "destination": [
      "obj-151",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      4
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
      "obj-141",
      5
     ],
     "destination": [
      "obj-157",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      6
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
      "obj-141",
      7
     ],
     "destination": [
      "obj-163",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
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
      "obj-141",
      9
     ],
     "destination": [
      "obj-169",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      10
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
      "obj-141",
      11
     ],
     "destination": [
      "obj-175",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      12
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
      "obj-141",
      13
     ],
     "destination": [
      "obj-181",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      14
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
      "obj-141",
      15
     ],
     "destination": [
      "obj-187",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      16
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
      "obj-141",
      17
     ],
     "destination": [
      "obj-193",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      18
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
      "obj-141",
      19
     ],
     "destination": [
      "obj-199",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      20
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
      "obj-141",
      21
     ],
     "destination": [
      "obj-205",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      22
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
      "obj-141",
      23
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
      "obj-141",
      24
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
      "obj-141",
      25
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
      "obj-141",
      26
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
      "obj-141",
      27
     ],
     "destination": [
      "obj-222",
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
      "obj-228",
      0
     ],
     "destination": [
      "obj-230",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      26
     ],
     "destination": [
      "obj-229",
      1
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      27
     ],
     "destination": [
      "obj-230",
      1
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
      "obj-229",
      2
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
      "obj-230",
      2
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
      "obj-229",
      3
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
      "obj-230",
      3
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      2
     ],
     "destination": [
      "obj-229",
      4
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      2
     ],
     "destination": [
      "obj-230",
      4
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      3
     ],
     "destination": [
      "obj-229",
      5
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      3
     ],
     "destination": [
      "obj-230",
      5
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      4
     ],
     "destination": [
      "obj-229",
      6
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      4
     ],
     "destination": [
      "obj-230",
      6
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      5
     ],
     "destination": [
      "obj-229",
      7
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      5
     ],
     "destination": [
      "obj-230",
      7
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      6
     ],
     "destination": [
      "obj-229",
      8
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      6
     ],
     "destination": [
      "obj-230",
      8
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      7
     ],
     "destination": [
      "obj-229",
      9
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      7
     ],
     "destination": [
      "obj-230",
      9
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      8
     ],
     "destination": [
      "obj-229",
      10
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      8
     ],
     "destination": [
      "obj-230",
      10
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      9
     ],
     "destination": [
      "obj-229",
      11
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      9
     ],
     "destination": [
      "obj-230",
      11
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      10
     ],
     "destination": [
      "obj-229",
      12
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      10
     ],
     "destination": [
      "obj-230",
      12
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      11
     ],
     "destination": [
      "obj-229",
      13
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      11
     ],
     "destination": [
      "obj-230",
      13
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      12
     ],
     "destination": [
      "obj-229",
      14
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      12
     ],
     "destination": [
      "obj-230",
      14
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      13
     ],
     "destination": [
      "obj-229",
      15
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      13
     ],
     "destination": [
      "obj-230",
      15
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      14
     ],
     "destination": [
      "obj-229",
      16
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      14
     ],
     "destination": [
      "obj-230",
      16
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      15
     ],
     "destination": [
      "obj-229",
      17
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      15
     ],
     "destination": [
      "obj-230",
      17
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      16
     ],
     "destination": [
      "obj-229",
      18
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      16
     ],
     "destination": [
      "obj-230",
      18
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      17
     ],
     "destination": [
      "obj-229",
      19
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      17
     ],
     "destination": [
      "obj-230",
      19
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      18
     ],
     "destination": [
      "obj-229",
      20
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      18
     ],
     "destination": [
      "obj-230",
      20
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      19
     ],
     "destination": [
      "obj-229",
      21
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      19
     ],
     "destination": [
      "obj-230",
      21
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      20
     ],
     "destination": [
      "obj-229",
      22
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      20
     ],
     "destination": [
      "obj-230",
      22
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      21
     ],
     "destination": [
      "obj-229",
      23
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      21
     ],
     "destination": [
      "obj-230",
      23
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      22
     ],
     "destination": [
      "obj-229",
      24
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      22
     ],
     "destination": [
      "obj-230",
      24
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      23
     ],
     "destination": [
      "obj-229",
      25
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      23
     ],
     "destination": [
      "obj-230",
      25
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      24
     ],
     "destination": [
      "obj-229",
      26
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      24
     ],
     "destination": [
      "obj-230",
      26
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      25
     ],
     "destination": [
      "obj-229",
      27
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-141",
      25
     ],
     "destination": [
      "obj-230",
      27
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-233",
      0
     ],
     "destination": [
      "obj-232",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-232",
      0
     ],
     "destination": [
      "obj-234",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-234",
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
      "obj-236",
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
      "obj-237",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-230",
      0
     ],
     "destination": [
      "obj-238",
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
      "obj-237",
      1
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
      "obj-238",
      1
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
      "obj-239",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-238",
      0
     ],
     "destination": [
      "obj-239",
      1
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-242",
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
      "obj-244",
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
      "obj-246",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-244",
      1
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
      "obj-246",
      1
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-246",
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
      "obj-239",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-254",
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
      "obj-255",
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
      "obj-257",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-257",
      0
     ],
     "destination": [
      "obj-259",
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
      "obj-262",
      0
     ],
     "destination": [
      "obj-261",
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
      "obj-263",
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
      "obj-266",
      0
     ],
     "destination": [
      "obj-265",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-265",
      0
     ],
     "destination": [
      "obj-267",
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
      "obj-1",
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
      "obj-269",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-269",
      0
     ],
     "destination": [
      "obj-271",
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
      "obj-1",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-273",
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
      "obj-1",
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
      "obj-277",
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
      "obj-278",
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
      "obj-1",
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
      "obj-281",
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
      "obj-285",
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
      "obj-286",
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
      "obj-288",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-288",
      0
     ],
     "destination": [
      "obj-290",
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
      "obj-293",
      0
     ],
     "destination": [
      "obj-292",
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
      "obj-294",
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
   },
   {
    "patchline": {
     "source": [
      "obj-297",
      0
     ],
     "destination": [
      "obj-296",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-296",
      0
     ],
     "destination": [
      "obj-298",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-298",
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
      "obj-301",
      0
     ],
     "destination": [
      "obj-300",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-300",
      0
     ],
     "destination": [
      "obj-302",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-302",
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
      "obj-304",
      0
     ],
     "destination": [
      "obj-305",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-305",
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
      "obj-307",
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
      "obj-308",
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
      "obj-309",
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
      "obj-310",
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
      "obj-311",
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
      "obj-312",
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