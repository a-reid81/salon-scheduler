#! /bin/bash



PSQL="psql -X --username=freecodecamp --dbname=salon --tuples-only --no-align -c"

trim() {
 
  sed -E 's/^[[:space:]]+|[[:space:]]+$//g'
}

# Create DB objects if they don't exist yet 
bootstrap() {
  # make sure database exists 
  psql -X --username=freecodecamp --dbname=postgres -tc \
    "SELECT 1 FROM pg_database WHERE datname='salon';" | grep -q 1 \
    || psql -X --username=freecodecamp --dbname=postgres -c "CREATE DATABASE salon;"

  # tables
  $PSQL "
    CREATE TABLE IF NOT EXISTS customers (
      customer_id SERIAL PRIMARY KEY,
      phone VARCHAR UNIQUE NOT NULL,
      name  VARCHAR NOT NULL
    );
    CREATE TABLE IF NOT EXISTS services (
      service_id SERIAL PRIMARY KEY,
      name VARCHAR NOT NULL
    );
    CREATE TABLE IF NOT EXISTS appointments (
      appointment_id SERIAL PRIMARY KEY,
      customer_id INT NOT NULL REFERENCES customers(customer_id),
      service_id  INT NOT NULL REFERENCES services(service_id),
      time VARCHAR NOT NULL
    );"

  # seed at least 3 services
  # (insert if not present)
  $PSQL "INSERT INTO services(service_id,name)
         VALUES (1,'cut')
         ON CONFLICT (service_id) DO NOTHING;"
  $PSQL "INSERT INTO services(name)
         SELECT 'color'
         WHERE NOT EXISTS (SELECT 1 FROM services WHERE name='color');"
  $PSQL "INSERT INTO services(name)
         SELECT 'perm'
         WHERE NOT EXISTS (SELECT 1 FROM services WHERE name='perm');"
}

print_menu() {
  # optional message passed as $1
  if [[ -n "$1" ]]; then
    echo "$1"
  else
    echo "Welcome to the salon, how can I help you?"
  fi

  # numbered list 
  SERVICES=$($PSQL "SELECT service_id||') '||name FROM services ORDER BY service_id;")
  echo "$SERVICES"
}


bootstrap

# show menu 
while true; do
  print_menu "$MENU_MESSAGE"
  read SERVICE_ID_SELECTED

  # verify service exists
  SERVICE_ROW=$($PSQL "SELECT service_id,name FROM services WHERE service_id=$SERVICE_ID_SELECTED;")
  if [[ -z "$SERVICE_ROW" ]]; then
    MENU_MESSAGE="I could not find that service. What would you like today?"
    continue
  fi

  SERVICE_NAME=$(echo "$SERVICE_ROW" | cut -d'|' -f2 | trim)

  # get phone
  echo "What's your phone number?"
  read CUSTOMER_PHONE

  # look up customer
  CUSTOMER_ROW=$($PSQL "SELECT customer_id,name FROM customers WHERE phone='$CUSTOMER_PHONE';")
  if [[ -z "$CUSTOMER_ROW" ]]; then
    # new customer 
    echo "I don't have a record for that phone number, what's your name?"
    read CUSTOMER_NAME
    CUSTOMER_NAME=$(echo "$CUSTOMER_NAME" | trim)
    $PSQL "INSERT INTO customers(phone,name) VALUES('$CUSTOMER_PHONE','$CUSTOMER_NAME');" >/dev/null
    CUSTOMER_ID=$($PSQL "SELECT customer_id FROM customers WHERE phone='$CUSTOMER_PHONE';")
  else
    CUSTOMER_ID=$(echo "$CUSTOMER_ROW" | cut -d'|' -f1 | trim)
    CUSTOMER_NAME=$(echo "$CUSTOMER_ROW" | cut -d'|' -f2 | trim)
  fi

  # appointment time
  echo "What time would you like your $SERVICE_NAME, $CUSTOMER_NAME?"
  read SERVICE_TIME

  # insert appointment
  $PSQL "INSERT INTO appointments(customer_id,service_id,time)
         VALUES($CUSTOMER_ID,$SERVICE_ID_SELECTED,'$SERVICE_TIME');" >/dev/null

  # required final line
  echo "I have put you down for a $SERVICE_NAME at $SERVICE_TIME, $CUSTOMER_NAME."
  break
done
