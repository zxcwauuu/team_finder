\getenv app_password TEAMFINDER_DB_PASSWORD
CREATE ROLE teamfinder_app LOGIN PASSWORD :'app_password';
ALTER DATABASE teamfinder OWNER TO teamfinder_app;
