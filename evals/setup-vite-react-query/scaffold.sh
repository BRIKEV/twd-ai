#!/usr/bin/env bash
# The common case: a Vite + React app with TanStack Query and no TWD yet. The
# query client is already a module singleton, so the cache reset has a path.
# It also has a json-server backend and a serve:dev script that starts both: TWD
# mocks the network, so the skill has to leave them alone.
set -euo pipefail
mkdir -p src/api public
git init -q -b main . 2>/dev/null || true
cat > package.json <<'EOF'
{
  "name": "todo-app",
  "private": true,
  "type": "module",
  "scripts": {
    "dev": "vite", "build": "tsc -b && vite build",
    "serve": "json-server --port 3001 db.json", "serve:dev": "run-p serve dev"
  },
  "dependencies": {
    "@tanstack/react-query": "^5.90.0", "react": "^19.1.0", "react-dom": "^19.1.0"
  },
  "devDependencies": {
    "@eslint/js": "^9.36.0", "@vitejs/plugin-react": "^5.0.0", "eslint": "^9.36.0",
    "json-server": "^1.0.0-beta.3", "npm-run-all": "^4.1.5",
    "typescript": "~5.9.0", "typescript-eslint": "^8.44.0", "vite": "^7.1.0"
  }
}
EOF
# As the Vite template ships it, so the .gitignore graders read a file in both arms.
printf 'node_modules\ndist\n*.local\n' > .gitignore
echo '{ "todos": [] }' > db.json
cat > eslint.config.js <<'EOF'
import js from '@eslint/js';
import tseslint from 'typescript-eslint';
import { defineConfig, globalIgnores } from 'eslint/config';

export default defineConfig([
  globalIgnores(['dist']),
  {
    files: ['**/*.{ts,tsx}'],
    extends: [js.configs.recommended, tseslint.configs.recommended],
  },
]);
EOF
cat > vite.config.ts <<'EOF'
import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

export default defineConfig({
  plugins: [react()],
});
EOF
echo '{ "files": [], "references": [{ "path": "./tsconfig.app.json" }] }' > tsconfig.json
echo '{ "compilerOptions": { "strict": true, "jsx": "react-jsx", "noEmit": true }, "include": ["src"] }' > tsconfig.app.json
cat > index.html <<'EOF'
<!doctype html>
<html><body><div id="root"></div><script type="module" src="/src/main.tsx"></script></body></html>
EOF
cat > src/query-client.ts <<'EOF'
import { QueryClient } from '@tanstack/react-query';

export const queryClient = new QueryClient();
EOF
cat > src/main.tsx <<'EOF'
import { createRoot } from 'react-dom/client';
import { QueryClientProvider } from '@tanstack/react-query';
import { queryClient } from './query-client';
import { TodoPage } from './TodoPage';

createRoot(document.getElementById('root')!).render(
  <QueryClientProvider client={queryClient}>
    <TodoPage />
  </QueryClientProvider>,
);
EOF
cat > src/api/todos.ts <<'EOF'
export type Todo = { id: number; title: string };

export async function getTodos(): Promise<Todo[]> {
  const res = await fetch('/api/todos');
  return res.json();
}
EOF
cat > src/TodoPage.tsx <<'EOF'
import { useQuery } from '@tanstack/react-query';
import { getTodos } from './api/todos';

export function TodoPage() {
  const { data = [] } = useQuery({ queryKey: ['todos'], queryFn: getTodos });
  return <ul>{data.map((t) => <li key={t.id}>{t.title}</li>)}</ul>;
}
EOF
