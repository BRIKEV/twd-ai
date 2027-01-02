#!/usr/bin/env bash
# An Angular CLI app with no TWD yet: no Vite config, so no twd() plugin to
# serve the mock service worker.
set -euo pipefail
mkdir -p src/app public
git init -q -b main . 2>/dev/null || true
cat > package.json <<'EOF'
{
  "name": "orders-app",
  "private": true,
  "scripts": { "start": "ng serve", "build": "ng build" },
  "dependencies": {
    "@angular/common": "^21.0.0", "@angular/core": "^21.0.0",
    "@angular/platform-browser": "^21.0.0", "rxjs": "~7.8.0", "tslib": "^2.8.0"
  },
  "devDependencies": {
    "@angular/build": "^21.0.0", "@angular/cli": "^21.0.0",
    "@angular/compiler-cli": "^21.0.0", "typescript": "~5.9.0"
  }
}
EOF
cat > angular.json <<'EOF'
{
  "$schema": "./node_modules/@angular/cli/lib/config/schema.json",
  "version": 1,
  "projects": {
    "orders-app": {
      "projectType": "application",
      "root": "",
      "sourceRoot": "src",
      "architect": {
        "build": {
          "builder": "@angular/build:application",
          "options": {
            "browser": "src/main.ts",
            "tsConfig": "tsconfig.app.json",
            "assets": [{ "glob": "**/*", "input": "public" }]
          },
          "configurations": {
            "production": { "outputHashing": "all" },
            "development": { "optimization": false, "sourceMap": true }
          },
          "defaultConfiguration": "production"
        },
        "serve": {
          "builder": "@angular/build:dev-server",
          "configurations": {
            "production": { "buildTarget": "orders-app:build:production" },
            "development": { "buildTarget": "orders-app:build:development" }
          },
          "defaultConfiguration": "development"
        }
      }
    }
  }
}
EOF
printf 'node_modules\ndist\n.angular\n' > .gitignore
echo '{ "compilerOptions": { "strict": true, "target": "ES2022", "module": "preserve", "experimentalDecorators": true } }' > tsconfig.json
echo '{ "extends": "./tsconfig.json", "include": ["src/**/*.ts"] }' > tsconfig.app.json
cat > src/index.html <<'EOF'
<!doctype html>
<html><head><base href="/"></head><body><app-root></app-root></body></html>
EOF
cat > src/main.ts <<'EOF'
import { bootstrapApplication } from '@angular/platform-browser';
import { provideHttpClient } from '@angular/common/http';
import { App } from './app/app';

bootstrapApplication(App, { providers: [provideHttpClient()] }).catch((err) => console.error(err));
EOF
cat > src/app/app.ts <<'EOF'
import { HttpClient } from '@angular/common/http';
import { Component, inject } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';

@Component({
  selector: 'app-root',
  template: `<h1>Orders</h1><ul>@for (order of orders(); track order.id) {<li>{{ order.name }}</li>}</ul>`,
})
export class App {
  orders = toSignal(inject(HttpClient).get<{ id: number; name: string }[]>('/api/orders'), { initialValue: [] });
}
EOF
