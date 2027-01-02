# Signal flow

How a signal travels through Feral, from the card input to the card output. There are three diagrams: the whole path for one source, the reverb for an ordinary source, and the path for a room mic (active acoustics). Each box names the controls you'll find in the app.

GitHub draws these diagrams from the text in this page, so a change to the engine changes this page in the same pull request.

## 1. The whole path

```mermaid
flowchart LR
    IN["Card input"] --> PIN["Patch<br/>Inputs tab"]
    PIN --> INP["Input<br/>trim · polarity · delay"]
    INP --> GT["Gate / expander<br/>key filter"]
    GT --> EQ["EQ<br/>HPF · 4 bands · shelves"]
    EQ --> CMP["Compressor<br/>single or multiband"]
    CMP --> LVL["Level<br/>fader · mute · source group VCA<br/>distance modelling · spread"]

    LVL -->|"sends"| REN["Output groups<br/>Delay · Robin Plus · VBAP · DBAP<br/>KNN · SPCAP · Pan"]
    LVL -->|"LFE send"| LFE["LFE group<br/>Equal · Delay · DBAP · Pan"]
    LVL -->|"reverb send"| REV["Rooms<br/>see diagram 2"]

    REN --> SUM(("Σ per<br/>speaker"))
    LFE --> SUM
    REV -->|"Reverb fader"| SUM

    SUM --> SYS["Speaker system layer<br/>alignment delay · EQ · trim<br/>polarity · limiter · mute"]
    SYS --> MST["Master fader<br/>and mute"]
    MST --> POUT["Patch<br/>Outputs tab"]
    POUT --> OUT["Card outputs"]

    SUM --> BIN["Binaural group<br/>HRTF per speaker"]
    CMP -.->|"PFL"| HP["Headphones<br/>Binaural L and R"]
    BIN -->|"mix or solo"| HP
    HP --> POUT
```

- Solo and PFL change only the headphones, never the speakers. PFL is taken after the compressor and before the fader.
- Cues, snapshots, motion, OSC and MIDI all act on the **Level**, **sends** and position of each source. They never touch the speaker system layer.

## 2. Reverb for an ordinary source

```mermaid
flowchart LR
    LVL["Source level<br/>after processing"] -->|"direct"| REN["Output groups<br/>the direct sound"]

    LVL -->|"early"| ES["Early send<br/>full distance drop"]
    ES --> IMG["16 image sources<br/>room box · walls"]
    IMG --> EPAN["Panned from the listener<br/>timed after the direct sound"]

    LVL -->|"late"| TS["Tail send<br/>send dB"]
    TS --> CF["Close / Far · Linearity · Fade-in<br/>or half the distance drop"]
    CF --> SUMR(("Σ every source<br/>in the room"))
    SUMR --> PRE["Pre-delay<br/>waits for the latest direct sound"]
    PRE --> ONS["Onset<br/>build-up"]
    ONS --> DIF["Diffusers<br/>Diffusion"]
    DIF --> FDN["Room network, 16 lines<br/>Decay · Lows · Highs · Modulation<br/>4 zones when shaping is on"]
    PRE --> CL["Cluster<br/>Gain vs tail · Room size · Diffusion"]
    FDN --> FIL["Late High-pass / Low-pass<br/>Gain and Delay shaping"]
    CL --> FIL
    FIL --> TRIM["Speaker trims<br/>Tail level · room speakers or subset"]

    EPAN --> RF["Reverb fader<br/>and mute"]
    TRIM --> RF
    RF --> SPK["Speakers"]
    REN --> SPK
```

- The direct sound is never delayed or changed by the reverb, and the reverb never reaches the listener before it.
- **How it sounds** (size, reverberance, heaviness, liveness, presence, envelopment) moves the settings in these boxes; it is not a separate stage.
- Solo runs each room a second time on the soloed sources' sends alone. PFL is dry.

## 3. A room mic (active acoustics)

```mermaid
flowchart LR
    MIC["Room mic input<br/>or the virtual venue"] --> PROC["Trim · EQ · compressor · delay"]
    PROC --> LVL["Level<br/>fader · VCA"]
    LVL --> MG["Mic gain<br/>from the calibration"]
    MG --> SEQ["Feedback EQ, 8 bands<br/>Signature EQ, 4 bands"]

    SEQ --> EB["Early bus<br/>gain · 4 flattening bands"]
    SEQ --> LB["Late bus<br/>gain · 4 flattening bands"]

    EB --> EM["Early Matrix, no reverb<br/>per speaker: Gain · Delay · Mute<br/>Global mute · Fill from geometry"]
    LB --> SEND["Reverb send<br/>held under roomMicMaxSendDB"]
    SEND --> LINE["Its own line in the room"]
    LINE --> UR["Unitary room, all-pass<br/>flat power gain<br/>Decay · size · bands from the room"]
    ORD["Ordinary sources'<br/>tail sends"] --> UR
    UR --> CL["Cluster"]
    UR --> FIL["Late High-pass / Low-pass"]
    CL --> FIL
    FIL --> TRIM["Speaker trims"]
    TRIM --> RF["Reverb fader<br/>sets the ordinary sends here"]

    EM --> SPK["Speakers"]
    RF --> SPK
    SPK -->|"sound in the hall"| HALL["The hall<br/>speaker to mic paths"]
    HALL -->|"back into the mics"| MIC

    HALL -.-> MON["Loop monitor<br/>Active Acoustics window"]
    HALL -.-> CAL["Calibration<br/>sweeps set the buses, EQ and mic gain"]
```

- A room mic never goes through the output groups' panning, and has no reflections or distance modelling.
- The early and late paths share one stability budget. The loop monitor compares the whole loop (speakers to mics, through the rooms and the Early Matrix) with the stability limits for that many channels.
- Close / Far, Onset and shaping apply only to the ordinary sources in the room; the Late filters shape the mics' lines too.
- The calibration's **Transfer** step mutes Early crosspoints where a mic is too close to a speaker; **Flatten Early** and **Flatten Late** set the two buses; **Feedback EQ** sets the shared EQ and the mic gain.

See [Input processing](06-processing.md), [Speakers and output groups](07-speakers.md), [Reverb rooms](09-reverb.md) and [Active acoustics](14-active-acoustics.md) for each control.
