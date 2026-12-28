// The stand-in app of lighthouse.yml's self-test: serves the pages of site/ as they are.
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';

const root = path.resolve(process.argv[2] ?? 'site');
const port = Number(process.env.PORT ?? 8080);
http.createServer((req, res) => {
  const name = new URL(req.url, 'http://localhost').pathname;
  const file = path.join(root, name === '/' ? 'index.html' : name);
  if (file.startsWith(root) && fs.existsSync(file) && fs.statSync(file).isFile()) {
    res.writeHead(200, {'content-type': 'text/html; charset=utf-8'});
    return res.end(fs.readFileSync(file));
  }
  res.writeHead(404, {'content-type': 'text/plain'});
  res.end('not found');
}).listen(port, process.env.HOST ?? '127.0.0.1', () => console.log(`listening on ${port}`));
