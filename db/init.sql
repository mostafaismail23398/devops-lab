CREATE TABLE IF NOT EXISTS items (
    id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(150) NOT NULL,
    description VARCHAR(255),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO items (name, description) VALUES
    ('Server Rack', 'Home lab main rack'),
    ('AWX Controller', 'Ansible Automation Platform node'),
    ('CheckMK', 'Monitoring node');
