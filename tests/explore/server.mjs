// The stand-in app of explore.yml's self-test: a static page and a small items API described by
// an OpenAPI document. BUG=1 makes GET /api/items/{id} answer 500 for a negative id, the kind of
// input the API fuzz must find. The id declares minimum 0, so a negative id breaks the schema and
// Schemathesis aims its schema-breaking cases at it: the coverage phase sends -1, just below the
// minimum, and with seed 1 the fuzzing phase's first round sends -1 too. Without the minimum a
// negative id is one valid value among many: the first fuzzing round sends none, and only the
// time-budgeted stateful phase may chance on one, which a slow or busy machine misses.
// /api/ping answers at once and /api/slow after one second: the read routes the load step passes
// on and fails on.
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';

const root = path.resolve(process.argv[2] ?? 'site');
const port = Number(process.env.PORT ?? 8080);
const bug = process.env.BUG === '1';
const items = new Map();
let nextId = 1;

const problem = {type: 'object', required: ['title'], properties: {title: {type: 'string'}}};
const item = {type: 'object', required: ['id', 'name'], properties: {id: {type: 'integer'}, name: {type: 'string'}}};
const spec = {
  openapi: '3.0.3',
  info: {title: 'Explore self-test API', version: '1.0.0'},
  paths: {
    '/api/items': {
      post: {
        operationId: 'createItem',
        requestBody: {required: true, content: {'application/json': {schema: {type: 'object', required: ['name'], properties: {name: {type: 'string', minLength: 1, maxLength: 80}}}}}},
        responses: {
          201: {description: 'created', content: {'application/json': {schema: item}}, links: {GetItem: {operationId: 'getItem', parameters: {id: '$response.body#/id'}}}},
          400: {description: 'refused', content: {'application/json': {schema: problem}}},
        },
      },
    },
    '/api/items/{id}': {
      get: {
        operationId: 'getItem',
        parameters: [{name: 'id', in: 'path', required: true, schema: {type: 'integer', minimum: 0}}],
        responses: {
          200: {description: 'found', content: {'application/json': {schema: item}}},
          404: {description: 'unknown', content: {'application/json': {schema: problem}}},
        },
      },
    },
  },
};

const send = (res, status, body) => {
  res.writeHead(status, {'content-type': 'application/json'});
  res.end(JSON.stringify(body));
};

http.createServer((req, res) => {
  const url = new URL(req.url, 'http://localhost');
  if (url.pathname === '/openapi.json') return send(res, 200, spec);
  if (url.pathname === '/api/ping') return send(res, 200, {ok: true});
  if (url.pathname === '/api/slow') return setTimeout(() => send(res, 200, {ok: true}), 1000);
  if (req.method === 'POST' && url.pathname === '/api/items') {
    let raw = '';
    req.on('data', (chunk) => { raw += chunk; });
    req.on('end', () => {
      let name;
      try { name = JSON.parse(raw).name; } catch { name = undefined; }
      if (typeof name !== 'string' || name.length === 0 || name.length > 80) return send(res, 400, {title: 'name must be 1 to 80 characters'});
      const created = {id: nextId++, name};
      items.set(created.id, created);
      send(res, 201, created);
    });
    return;
  }
  const match = /^\/api\/items\/(-?\d+)$/.exec(url.pathname);
  if (req.method === 'GET' && match) {
    const id = Number(match[1]);
    if (bug && id < 0) return send(res, 500, {title: 'negative id'});
    return items.has(id) ? send(res, 200, items.get(id)) : send(res, 404, {title: 'no such item'});
  }
  if (req.method === 'GET') {
    const file = path.join(root, url.pathname === '/' ? 'index.html' : url.pathname);
    if (file.startsWith(root) && fs.existsSync(file) && fs.statSync(file).isFile()) {
      res.writeHead(200, {'content-type': 'text/html'});
      return res.end(fs.readFileSync(file));
    }
  }
  send(res, 404, {title: 'not found'});
}).listen(port, process.env.HOST ?? '127.0.0.1', () => console.log(`listening on ${port}`));
