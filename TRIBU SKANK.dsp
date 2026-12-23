declare name "TRIBU SKANK";
declare description "Polyphonic saw and pulse skank with a per-voice filter envelope.";
import("stdfaust.lib");

// MAGDA's polyphonic wrapper assigns these controls per MIDI voice.
freq = hslider("freq", 440, 20, 20000, 0.01);
gain = hslider("gain", 0.5, 0, 1, 0.01);
gate = button("gate");

cutoff = hslider("Cutoff [unit:Hz] [scale:log] [idx:0]", 350, 180, 4000, 1);
resonance = hslider("Resonance [idx:1]", 0.43, 0, 1, 0.001);
depth = hslider("Envelope Depth [unit:Hz] [idx:2]", 4150, 0, 12000, 1);
decay = hslider("Filter Decay [unit:ms] [scale:log] [idx:3]", 65, 10, 400, 1);
width = hslider("Pulse Width [idx:4]", 0.33, 0.08, 0.92, 0.001);
mix = hslider("Oscillator Mix [idx:5]", 0.54, 0, 1, 0.001);

// Normalize the exponential segment to reach zero at the specified time.
fall(x) = (exp(-4.5 * min(1.0, max(0.0, x))) - exp(-4.5)) / (1.0 - exp(-4.5));

filterEnvelope(g) = held * fall(releaseAge / (0.030 * ma.SR))
with {
    on = g > 0;
    age = (+(1) : *(on)) ~ _;
    releaseAge = (+(1) : *(1 - on)) ~ _;
    attackSamples = 0.003 * ma.SR;
    decaySamples = decay * 0.001 * ma.SR;
    active = select2(age <= attackSamples,
        fall((age - attackSamples) / decaySamples),
        age / attackSamples);
    held = active : ba.sAndH(on);
};

osc = (1.0 - mix) * os.sawtooth(freq) + mix * os.pulsetrain(freq, width);
opening = min(0.43 * ma.SR, cutoff + depth * filterEnvelope(gate));
q = 0.707 + 6.0 * resonance * resonance;
amp = en.adsr(0.002, 0.090, 0.0, 0.040, gate);

voice = ((osc : fi.resonlp(opening, q, 1.0)) * amp * gain * 0.28)
    : fi.highpass(2, 180);
process = voice <: _, _;
