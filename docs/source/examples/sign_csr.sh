# Sign the CSR using the CA certificate and Private Key
openssl x509 -req -days 3650 -sha384 -in example.csr \
-CA root_cert.pem -CAkey root_key.pem \
-CAcreateserial \
-out example_cert.pem \
-copy_extensions copy \
-extfile <(printf "basicConstraints=critical,CA:FALSE\nextendedKeyUsage=serverAuth,clientAuth\n")

# Check the names in the signed certificate
openssl x509 -in example_cert.pem -noout -ext subjectAltName
