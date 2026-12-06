# Tema de acesso Wonder

O tema `wonder` personaliza as páginas nativas de autenticação do Keycloak sem alterar o fluxo OAuth/OpenID Connect do projeto.

Em uma instalação nova, o tema é selecionado pelo arquivo `wonder-realm.json`. Quando o volume do Keycloak já existe, recrie apenas o contêiner e selecione o tema uma vez no realm atual:

```powershell
docker compose up -d --force-recreate keycloak
docker exec pi-wonder-keycloak-1 sh -lc '/opt/keycloak/bin/kcadm.sh config credentials --server http://localhost:8080 --realm master --user "$KEYCLOAK_ADMIN" --password "$KEYCLOAK_ADMIN_PASSWORD" >/dev/null && /opt/keycloak/bin/kcadm.sh update realms/wonder -s loginTheme=wonder'
```

Não é necessário apagar o volume ou recriar usuários.
