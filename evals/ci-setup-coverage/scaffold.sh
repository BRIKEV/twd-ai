#!/usr/bin/env bash
# A Vite + React app set up for TWD, with a Testing Library component test and
# no webServer, coverage or CI yet. Its dev script is called `start`.
set -euo pipefail
mkdir -p src/twd-tests public
cat > package.json <<'EOF'
{
  "name": "counter-app",
  "private": true,
  "type": "module",
  "scripts": { "start": "vite", "build": "vite build", "test:ci": "npx twd-cli run" },
  "dependencies": { "react": "^19.1.0", "react-dom": "^19.1.0" },
  "devDependencies": {
    "@testing-library/react": "^16.3.0", "@vitejs/plugin-react": "^5.0.0",
    "typescript": "^5.9.0", "vite": "^7.1.0", "twd-js": "^1.17.0", "twd-cli": "^1.16.0"
  }
}
EOF
cat > vite.config.ts <<'EOF'
import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
import { twd } from 'twd-js/vite-plugin';

export default defineConfig({
  plugins: [react(), twd({ testFilePattern: '/**/*.twd.test.{ts,tsx}', open: true, position: 'left' })],
});
EOF
echo '{ "url": "http://localhost:5173", "coverage": false }' > twd.config.json
printf 'node_modules/\n.twd/\n' > .gitignore
echo '// mock service worker placeholder' > public/mock-sw.js
cat > src/Counter.tsx <<'EOF'
import { useState } from 'react';

export function Counter() {
  const [count, setCount] = useState(0);
  return <button onClick={() => setCount((c) => c + 1)}>Count: {count}</button>;
}
EOF
cat > src/twd-tests/counter.twd.test.tsx <<'EOF'
import { twd, userEvent } from "twd-js";
import { describe, it, afterEach } from "twd-js/runner";
import { cleanup, render, screen } from "@testing-library/react";
import { Counter } from "../Counter";

describe("Counter", () => {
  afterEach(() => {
    cleanup();
  });

  it("should count clicks", async () => {
    render(<Counter />);
    await userEvent.click(await screen.findByRole("button", { name: "Count: 0" }));
    twd.should(await screen.findByRole("button", { name: "Count: 1" }), "be.visible");
  });
});
EOF
