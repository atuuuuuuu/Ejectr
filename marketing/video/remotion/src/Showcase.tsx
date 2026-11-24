import React from 'react';
import { AbsoluteFill, Audio, Easing, Img, interpolate, OffthreadVideo, Sequence, staticFile, useCurrentFrame } from 'remotion';
import take from '../public/take.json';

export const FPS = 60;
export const W = 1920;
export const H = 1080;
const s = (sec: number) => Math.round(sec * FPS);
const SANS = '"SF Pro Display", -apple-system, system-ui, "Helvetica Neue", Arial, sans-serif';
// Ejectr's brand (Sources/Ejectr/Brand.swift): sky #45B0FF to indigo #544DED.
const SKY = '#45B0FF';
const INDIGO = '#544DED';
const ease = Easing.bezier(0.22, 1, 0.36, 1);

const INTRO = 3.8;
const TAKE_FROM = 0.6;           // source second the app shot starts at
const TAKE_LEN = 10.4;
const OUTRO = 4.2;
export const TOTAL = s(INTRO + TAKE_LEN + OUTRO);

const fade = (f: number, a: number, b: number, d = 16) =>
  interpolate(f, [a, a + d, b - d, b], [0, 1, 1, 0], { extrapolateLeft: 'clamp', extrapolateRight: 'clamp' });
const rise = (f: number, a: number) => interpolate(f, [a, a + 26], [18, 0], { easing: ease, extrapolateLeft: 'clamp', extrapolateRight: 'clamp' });

export const Background: React.FC = () => (
  <AbsoluteFill style={{ background: `radial-gradient(1300px 800px at 50% 30%, #1d3f8f 0%, #141a52 58%, #0a0c2a 100%)` }} />
);

const Caption: React.FC<{ a: number; b: number; children: React.ReactNode; sub?: React.ReactNode }> = ({ a, b, children, sub }) => {
  const f = useCurrentFrame();
  return (
    <div style={{ position: 'absolute', top: 70, width: W, textAlign: 'center', fontFamily: SANS, color: 'white',
      opacity: fade(f, a, b), transform: `translateY(${rise(f, a)}px)` }}>
      <div style={{ fontSize: 70, fontWeight: 700, letterSpacing: -1.5 }}>{children}</div>
      {sub && <div style={{ fontSize: 34, fontWeight: 500, color: 'rgba(255,255,255,.7)', marginTop: 6 }}>{sub}</div>}
    </div>
  );
};

/** The opening line: the macOS error everyone has seen. */
const Intro: React.FC = () => {
  const f = useCurrentFrame();
  const end = s(INTRO);
  const q = interpolate(f, [s(2.1), s(2.5)], [0, 1], { extrapolateLeft: 'clamp', extrapolateRight: 'clamp' });
  return (
    <AbsoluteFill style={{ alignItems: 'center', justifyContent: 'center', fontFamily: SANS, color: 'white', opacity: fade(f, 0, end, 18) }}>
      <div style={{ fontSize: 66, fontWeight: 700, letterSpacing: -1.2, textAlign: 'center', lineHeight: 1.2, maxWidth: 1500,
        transform: `translateY(${rise(f, 4)}px)` }}>
        “The disk wasn’t ejected because one or more programs may be using it.”
      </div>
      <div style={{ fontSize: 46, fontWeight: 600, marginTop: 44, color: SKY, opacity: q }}>Which programs?</div>
    </AbsoluteFill>
  );
};

/** The real recording of Ejectr's panel, floating on the background. */
const AppShot: React.FC = () => {
  const f = useCurrentFrame();
  const k = 2.9; // display px per point
  const w = take.w * k, h = take.h * k;
  const scale = interpolate(f, [0, s(TAKE_LEN)], [1, 1.04]);
  return (
    <AbsoluteFill style={{ opacity: fade(f, 0, s(TAKE_LEN), 14) }}>
      <div style={{ position: 'absolute', left: W / 2 - w / 2, top: 230, width: w, height: h, borderRadius: 26, overflow: 'hidden',
        transform: `scale(${scale})`, transformOrigin: '50% 0%',
        boxShadow: `0 50px 120px rgba(0,0,0,.55), 0 0 0 1px rgba(255,255,255,.08), 0 0 140px ${INDIGO}55` }}>
        <OffthreadVideo src={staticFile('take.mov')} startFrom={s(TAKE_FROM)} muted style={{ width: w, height: h }} />
      </div>
    </AbsoluteFill>
  );
};

const Outro: React.FC = () => {
  const f = useCurrentFrame();
  return (
    <AbsoluteFill style={{ alignItems: 'center', justifyContent: 'center', fontFamily: SANS, color: 'white', opacity: fade(f, 0, s(OUTRO) + 30, 18) }}>
      <Img src={staticFile('logo.png')} style={{ width: 300, height: 300, transform: `translateY(${rise(f, 0)}px)` }} />
      <div style={{ fontSize: 96, fontWeight: 800, letterSpacing: -2, marginTop: 4 }}>Ejectr</div>
      <div style={{ fontSize: 38, fontWeight: 500, color: 'rgba(255,255,255,.75)', marginTop: 8 }}>
        Free and open source for macOS
      </div>
      <div style={{ fontSize: 34, fontWeight: 600, color: SKY, marginTop: 26 }}>github.com/atuuuuuuu/Ejectr</div>
    </AbsoluteFill>
  );
};

export const Showcase: React.FC = () => {
  // Caption times follow the real clicks logged by make.sh (seconds into the take).
  const at = (sourceSec: number) => s(INTRO + sourceSec - TAKE_FROM);
  const eject = at(take.eject), quit = at(take.quit), end = s(INTRO + TAKE_LEN);
  return (
    <AbsoluteFill>
      <Background />
      <Audio src={staticFile('music.wav')} volume={0.5} />
      <Sequence durationInFrames={s(INTRO)}><Intro /></Sequence>
      <Sequence from={s(INTRO)} durationInFrames={s(TAKE_LEN)}><AppShot /></Sequence>
      <Caption a={s(INTRO)} b={eject + s(0.6)}>Ejectr lists your drives.</Caption>
      <Caption a={eject + s(0.6)} b={quit + s(0.2)} sub="In plain English, with a button to fix it.">It tells you who’s using it.</Caption>
      <Caption a={quit + s(0.2)} b={end}>Quit it. Ejectr ejects for you.</Caption>
      <Sequence from={eject}><Audio src={staticFile('click.wav')} volume={0.7} /></Sequence>
      <Sequence from={quit}><Audio src={staticFile('click.wav')} volume={0.7} /></Sequence>
      <Sequence from={quit + s(1.4)}><Audio src={staticFile('chime.wav')} volume={0.6} /></Sequence>
      <Sequence from={end}><Outro /></Sequence>
    </AbsoluteFill>
  );
};
