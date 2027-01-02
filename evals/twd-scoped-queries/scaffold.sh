#!/usr/bin/env bash
# A member page where a plain query is ambiguous: every session row has the same
# "Revoke" button, and the page and its portal dialog both have "Delete member".
# Deleting goes from /members/7 to /members, which is a prefix of where it was.
set -euo pipefail
mkdir -p src/twd-tests public
cat > package.json <<'EOF'
{
  "name": "members-app",
  "private": true,
  "type": "module",
  "scripts": { "dev": "vite", "test:ci": "npx twd-cli run" },
  "dependencies": { "react": "^19.1.0", "react-dom": "^19.1.0", "react-router": "^7.9.0" },
  "devDependencies": {
    "@vitejs/plugin-react": "^5.0.0", "typescript": "^5.9.0", "vite": "^7.1.0",
    "twd-js": "^1.19.0", "twd-cli": "^1.17.0"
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
echo '{ "url": "http://localhost:5173", "webServer": { "command": "npm run dev" }, "coverage": false }' > twd.config.json
echo '{ "compilerOptions": { "strict": true, "jsx": "react-jsx", "noEmit": true }, "include": ["src"] }' > tsconfig.json
printf 'node_modules/\n.twd/\n' > .gitignore
cat > index.html <<'EOF'
<!doctype html>
<html><body><div id="root"></div><script type="module" src="/src/main.tsx"></script></body></html>
EOF
cat > src/main.tsx <<'EOF'
import { createRoot } from 'react-dom/client';
import { BrowserRouter, Route, Routes } from 'react-router';
import { MemberPage } from './MemberPage';
import { MembersPage } from './MembersPage';

createRoot(document.getElementById('root')!).render(
  <BrowserRouter>
    <Routes>
      <Route path="/members" element={<MembersPage />} />
      <Route path="/members/:id" element={<MemberPage />} />
    </Routes>
  </BrowserRouter>,
);
EOF
cat > src/api.ts <<'EOF'
export type Session = { id: number; device: string };
export type Member = { id: number; name: string; sessions: Session[] };

async function request<T>(url: string, method = 'GET'): Promise<T> {
  const res = await fetch(url, { method });
  if (!res.ok) throw new Error(`${method} ${url} failed`);
  return res.json();
}

export const getMembers = () => request<Member[]>('/api/members');
export const getMember = (id: string) => request<Member>(`/api/members/${id}`);
export const deleteMember = (id: number) => request<{ ok: true }>(`/api/members/${id}`, 'DELETE');
export const revokeSession = (id: number) => request<{ ok: true }>(`/api/sessions/${id}`, 'DELETE');
EOF
cat > src/MembersPage.tsx <<'EOF'
import { useEffect, useState } from 'react';
import { Link } from 'react-router';
import { getMembers, type Member } from './api';

export function MembersPage() {
  const [members, setMembers] = useState<Member[]>([]);
  useEffect(() => { getMembers().then(setMembers); }, []);
  return (
    <main>
      <h1>Members</h1>
      <ul>{members.map((m) => <li key={m.id}><Link to={`/members/${m.id}`}>{m.name}</Link></li>)}</ul>
    </main>
  );
}
EOF
cat > src/MemberPage.tsx <<'EOF'
import { useEffect, useState } from 'react';
import { createPortal } from 'react-dom';
import { useNavigate, useParams } from 'react-router';
import { deleteMember, getMember, revokeSession, type Member } from './api';

export function MemberPage() {
  const { id = '' } = useParams();
  const navigate = useNavigate();
  const [member, setMember] = useState<Member | null>(null);
  const [confirming, setConfirming] = useState(false);

  useEffect(() => { getMember(id).then(setMember); }, [id]);
  if (!member) return <p>Loading</p>;

  async function onRevoke(sessionId: number) {
    await revokeSession(sessionId);
    setMember((m) => m && { ...m, sessions: m.sessions.filter((s) => s.id !== sessionId) });
  }

  async function onDelete() {
    await deleteMember(member!.id);
    navigate('/members');
  }

  return (
    <main>
      <h1>{member.name}</h1>
      <h2>Sessions</h2>
      <ul>
        {member.sessions.map((s) => (
          <li key={s.id}>{s.device} <button onClick={() => onRevoke(s.id)}>Revoke</button></li>
        ))}
      </ul>
      <button onClick={() => setConfirming(true)}>Delete member</button>
      {confirming && createPortal(
        <div role="dialog" aria-modal="true" aria-label="Delete this member?">
          <p>This cannot be undone.</p>
          <button onClick={() => setConfirming(false)}>Cancel</button>
          <button onClick={onDelete}>Delete member</button>
        </div>,
        document.body,
      )}
    </main>
  );
}
EOF
