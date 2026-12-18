#!/usr/bin/env node
'use strict';

/**
 * Generic Postman collection/environment sync via official API.
 *
 * Usage:
 * POSTMAN_API_KEY=<token> node ~/.cursor/skills/expert-postman/scripts/postman-sync.js
 *
 * Optional args:
 * --repo-name <name>
 * --env-prefix <local|dev|...>
 * --workspace-id <postman-workspace-id> (ou env POSTMAN_WORKSPACE_ID; obrigatorio)
 * --collection-file <path-to-postman-collection.json>
 * --env-file <path-to-environment-values.json>
 */

const fs = require('node:fs');
const path = require('node:path');
const https = require('node:https');

const POSTMAN_BASE = 'api.getpostman.com';

function parseArgs(argv) {
  const args = {};
  for (let i = 2; i < argv.length; i += 1) {
    const token = argv[i];
    if (!token.startsWith('--')) continue;
    const key = token.slice(2);
    const value = argv[i + 1];
    if (!value || value.startsWith('--')) {
      args[key] = true;
      continue;
    }
    args[key] = value;
    i += 1;
  }
  return args;
}

const args = parseArgs(process.argv);
const repoName = args['repo-name'] || path.basename(process.cwd());
const envPrefix = args['env-prefix'] || 'local';
const environmentName = `${envPrefix} ${repoName}`;
const workspaceId = args['workspace-id'] || process.env.POSTMAN_WORKSPACE_ID;
const collectionFile =
  args['collection-file'] ||
  path.resolve(process.cwd(), 'scripts', 'postman-collection.json');
const envFile = args['env-file'] || null;
const apiKey = process.env.POSTMAN_API_KEY || POSTMAN_API_KEY;
if (!apiKey) {
  console.error('POSTMAN_API_KEY ausente. Exporte a variavel de ambiente antes de executar.');
  process.exit(1);
}
if (!workspaceId) {
  console.error('Workspace ausente. Informe --workspace-id ou exporte POSTMAN_WORKSPACE_ID.');
  process.exit(1);
}

function request(method, pathname, body = null) {
  return new Promise((resolve, reject) => {
    const options = {
      hostname: POSTMAN_BASE,
      method,
      path: pathname,
      headers: {
        Authorization: `Bearer ${apiKey}`,
        'Content-Type': 'application/json',
      },
    };

    const req = https.request(options, (res) => {
      let data = '';
      res.on('data', (chunk) => {
        data += chunk;
      });
      res.on('end', () => {
        const isJson = (res.headers['content-type'] || '').includes('application/json');
        const parsed = data && isJson ? safeJsonParse(data) : {};
        if ((res.statusCode || 500) >= 400) {
          reject(
            new Error(
              `HTTP ${res.statusCode} ${method} ${pathname}\n${data || JSON.stringify(parsed)}`
            )
          );
          return;
        }
        resolve(parsed || {});
      });
    });

    req.on('error', reject);
    if (body) req.write(typeof body === 'string' ? body : JSON.stringify(body));
    req.end();
  });
}

function safeJsonParse(raw) {
  try {
    return JSON.parse(raw);
  } catch {
    return {};
  }
}

function normalizeEnvEntry(key, value) {
  const lowered = String(key).toLowerCase();
  const isSecret =
    lowered.includes('token') ||
    lowered.includes('password') ||
    lowered.includes('secret') ||
    lowered.endsWith('key');

  return {
    key,
    value: value == null ? '' : String(value),
    enabled: true,
    type: isSecret ? 'secret' : 'default',
  };
}

function mergeEnvValues(baseValues, extraValues) {
  const map = new Map();
  baseValues.forEach((entry) => map.set(entry.key, entry));
  extraValues.forEach((entry) => map.set(entry.key, entry));
  return Array.from(map.values());
}

function loadEnvValues() {
  const defaults = [
    { key: 'baseUrl', value: process.env.POSTMAN_BASE_URL || 'http://localhost:3000', enabled: true, type: 'default' },
    { key: 'token', value: '', enabled: true, type: 'secret' },
    { key: 'expectedStatus', value: '200', enabled: true, type: 'default' },
  ];

  if (!envFile || !fs.existsSync(envFile)) return defaults;

  const content = fs.readFileSync(envFile, 'utf8');
  const parsed = JSON.parse(content);

  if (Array.isArray(parsed)) {
    return mergeEnvValues(defaults, parsed);
  }

  const extras = Object.entries(parsed).map(([k, v]) => normalizeEnvEntry(k, v));
  return mergeEnvValues(defaults, extras);
}

async function getWorkspaceRefs(targetWorkspaceId) {
  const data = await request('GET', `/workspaces/${targetWorkspaceId}`);
  const workspace = data.workspace || {};
  return {
    collections: workspace.collections || [],
    environments: workspace.environments || [],
  };
}

function resolveUidByName(refs, name) {
  const match = refs.find((item) => item.name === name);
  return match?.uid || null;
}

async function syncCollection(collectionUid, payload) {
  if (collectionUid) {
    const current = await request('GET', `/collections/${collectionUid}`);
    const existingInfo = current.collection?.info || {};

    payload.info = {
      ...payload.info,
      _postman_id: existingInfo._postman_id || payload.info?._postman_id,
      uid: existingInfo.uid || collectionUid,
      name: repoName,
    };

    await request('PUT', `/collections/${collectionUid}`, { collection: payload });
    return collectionUid;
  }

  payload.info = { ...(payload.info || {}), name: repoName };
  const created = await request('POST', `/collections?workspace=${workspaceId}`, {
    collection: payload,
  });
  return created.collection?.uid || null;
}

async function syncEnvironment(environmentUid, values) {
  const payload = {
    environment: {
      name: environmentName,
      values,
    },
  };

  if (environmentUid) {
    await request('PUT', `/environments/${environmentUid}`, payload);
    return environmentUid;
  }

  const created = await request('POST', `/environments?workspace=${workspaceId}`, payload);
  return created.environment?.uid || null;
}

async function main() {
  if (!fs.existsSync(collectionFile)) {
    throw new Error(`Collection file not found: ${collectionFile}`);
  }

  const collectionPayload = JSON.parse(fs.readFileSync(collectionFile, 'utf8'));
  const envValues = loadEnvValues();

  const refs = await getWorkspaceRefs(workspaceId);
  const collectionUid = resolveUidByName(refs.collections, repoName);
  const environmentUid = resolveUidByName(refs.environments, environmentName);

  const finalCollectionUid = await syncCollection(collectionUid, collectionPayload);
  const finalEnvironmentUid = await syncEnvironment(environmentUid, envValues);

  console.log(
    `[postman-sync] workspace=${workspaceId} collection="${repoName}" uid=${finalCollectionUid || 'n/a'}`
  );
  console.log(
    `[postman-sync] environment="${environmentName}" uid=${finalEnvironmentUid || 'n/a'}`
  );
  console.log(
    `[postman-sync] values=${envValues.map((v) => v.key).join(', ')}`
  );
}

main().catch((error) => {
  console.error('[postman-sync] failed');
  console.error(error?.message || error);
  process.exit(1);
});
