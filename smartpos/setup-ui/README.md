# Painel /setup (React + shadcn)

Interface do painel de caixas POS. O build de produção é gravado em `../api/www` e servido pela API em `/setup`.

```bat
npm install
npm run build
```

Para desenvolver com a API já no ar em `:9000`:

```bat
npm run dev
```

O Vite encaminha as rotas `/setup/*` da API.
