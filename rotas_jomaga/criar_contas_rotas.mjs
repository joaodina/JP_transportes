// Execute localmente com Node.js 18+; nunca coloque a chave service_role no site.
import { randomInt } from 'node:crypto';
import { appendFile, mkdir } from 'node:fs/promises';
import { homedir } from 'node:os';
import { join } from 'node:path';

const supabaseUrl = process.env.SUPABASE_URL;
const serviceRoleKey = process.env.SUPABASE_SERVICE_ROLE_KEY;

if (!supabaseUrl || !serviceRoleKey) {
  throw new Error('Defina SUPABASE_URL e SUPABASE_SERVICE_ROLE_KEY no ambiente.');
}

const baseUrl = supabaseUrl.replace(/\/+$/, '');
const headers = {
  apikey: serviceRoleKey,
  Authorization: `Bearer ${serviceRoleKey}`,
  'Content-Type': 'application/json'
};
const consoantes = 'bcdfghjkmnpqrstvwz';
const vogais = 'aeou';
const credentialPath = join(homedir(), 'credenciais-rotas.txt');

async function requestJson(url, options = {}) {
  const response = await fetch(url, {
    ...options,
    headers: { ...headers, ...(options.headers || {}) }
  });
  const text = await response.text();
  let body = null;
  if (text) {
    try {
      body = JSON.parse(text);
    } catch {
      body = text;
    }
  }
  if (!response.ok) {
    throw new Error(`${response.status} ${response.statusText}: ${JSON.stringify(body)}`);
  }
  return body;
}

function gerarSenha() {
  const silabas = Array.from({ length: 3 }, () =>
    consoantes[randomInt(consoantes.length)] +
    vogais[randomInt(vogais.length)] +
    consoantes[randomInt(consoantes.length)] +
    vogais[randomInt(vogais.length)]
  );
  const numeros = String(randomInt(10000)).padStart(4, '0');
  return `${silabas[0]}-${silabas[1]}-${silabas[2]}-${numeros}`;
}

async function listarUsuarios() {
  const usuarios = [];
  let pagina = 1;

  while (true) {
    const resultado = await requestJson(
      `${baseUrl}/auth/v1/admin/users?page=${pagina}&per_page=1000`
    );
    const lote = resultado.users || [];
    usuarios.push(...lote);
    if (lote.length < 1000) return usuarios;
    pagina++;
  }
}

async function criarUsuario(email, password) {
  return requestJson(`${baseUrl}/auth/v1/admin/users`, {
    method: 'POST',
    body: JSON.stringify({
      email,
      password,
      email_confirm: true
    })
  });
}

async function salvarRota(userId, rota) {
  await requestJson(`${baseUrl}/rest/v1/contas_rotas?on_conflict=user_id`, {
    method: 'POST',
    headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
    body: JSON.stringify([{ user_id: userId, rota }])
  });
}

await mkdir(homedir(), { recursive: true });
const usuariosExistentes = await listarUsuarios();
const porEmail = new Map(
  usuariosExistentes
    .filter(usuario => usuario.email)
    .map(usuario => [usuario.email.toLowerCase(), usuario])
);

let novasContas = 0;
for (let numero = 1; numero <= 25; numero++) {
  const sufixo = String(numero).padStart(2, '0');
  const login = `rota${sufixo}`;
  const email = `${login}@rotas.local`;
  const rota = `Rota ${sufixo}`;
  let usuario = porEmail.get(email);

  if (!usuario) {
    const password = gerarSenha();
    const criado = await criarUsuario(email, password);
    usuario = criado.user || criado;
    if (!usuario.id) {
      throw new Error(`O Supabase não retornou o ID da conta ${login}.`);
    }

    await appendFile(
      credentialPath,
      `Login: ${login}\nSenha: ${password}\nRota: ${rota}\n\n`,
      { encoding: 'utf8', mode: 0o600 }
    );
    novasContas++;
    console.log(`Criada: ${login} — ${rota}`);
  } else {
    console.log(`Já existia: ${login}; senha não alterada.`);
  }

  await salvarRota(usuario.id, rota);
}

console.log(`Configuração concluída. Rotas associadas: 25.`);
if (novasContas > 0) {
  console.log(`Credenciais das novas contas salvas em: ${credentialPath}`);
  console.log('Guarde esse arquivo em local privado e apague-o após distribuir as senhas.');
} else {
  console.log('Nenhuma senha foi gerada ou alterada.');
}
