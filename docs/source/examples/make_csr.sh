# below adds subjectAltName to the CSR
openssl req -new -nodes -sha384 \
-subj "/CN=<common-name>/O=<organization>/ST=<state>/C=<country>" \
-extensions v3_req \
-reqexts SAN \
-newkey rsa:4096 -keyout example_key.pem \
-out example.csr \
-config <(cat /etc/ssl/openssl.cnf <(printf "[SAN]\nsubjectAltName=DNS:<dns-name>,IP:<ip-address>"))
