import React from 'react';
import { AbsoluteFill, Composition, Img, staticFile } from 'remotion';
import { Background, FPS, H, Showcase, TOTAL, W } from './Showcase';

const Thumbnail: React.FC = () => (
  <AbsoluteFill style={{ alignItems: 'center', justifyContent: 'center', flexDirection: 'row', gap: 70,
    fontFamily: '"SF Pro Display", -apple-system, system-ui, sans-serif', color: 'white' }}>
    <Background />
    <Img src={staticFile('logo.png')} style={{ width: 460, height: 460, zIndex: 1 }} />
    <div style={{ zIndex: 1, maxWidth: 1000 }}>
      <div style={{ fontSize: 150, fontWeight: 800, letterSpacing: -4 }}>Ejectr</div>
      <div style={{ fontSize: 56, fontWeight: 600, lineHeight: 1.2, color: 'rgba(255,255,255,.8)' }}>
        “The disk wasn’t ejected…”<br />Now you know who has it.
      </div>
    </div>
  </AbsoluteFill>
);

export const Root: React.FC = () => (
  <>
    <Composition id="Showcase" component={Showcase} durationInFrames={TOTAL} fps={FPS} width={W} height={H} />
    <Composition id="Thumbnail" component={Thumbnail} durationInFrames={1} fps={FPS} width={W} height={H} />
  </>
);
