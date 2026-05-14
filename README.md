# README

```sh
cd kamal-target && docker-compose up --build # this starts the server where kamal deploys the rails app
kamal setup # assuming you have the credentials nicely setup
```

Example credentials - currently the kamal accessories uses the separate user/password/name and rails itself uses url # TODO: figure out if there is a way to use only url part somehow, maybe some rails helper to split those to kamal secrets... :thinking
```yaml

db:
  user: bugguard
  password: super_secure_password_123
  name: bugguard_production
  # Make sure they match
  url: postgres://bugguard:super_secure_password_123@bugguard-db/bugguard_production
```
