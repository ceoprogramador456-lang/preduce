CREATE DATABASE IF NOT EXISTS banco;

USE banco;

CREATE TABLE IF NOT EXISTS cliente (
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    usuario VARCHAR(255) NOT NULL UNIQUE,
    senha VARCHAR(255) NOT NULL, 
    telefone VARCHAR(15) NOT NULL,
    endereco VARCHAR(255) NOT NULL
);

CREATE TABLE IF NOT EXISTS pessoa_fisica (
    cliente_id INT UNSIGNED,
    cpf VARCHAR(14) NOT NULL UNIQUE,
    data_nasc DATE NOT NULL,
    sexo ENUM('Masculino', 'Feminino', 'Outros') NOT NULL,
    nome VARCHAR(255) NOT NULL,
    FOREIGN KEY (cliente_id) REFERENCES cliente(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS pessoa_juridica (
    cliente_id INT UNSIGNED,
    cnpj VARCHAR(18) NOT NULL UNIQUE,
    razao_social VARCHAR(255) NOT NULL,
    nome_fantasia VARCHAR(255) NOT NULL,
    fundacao DATE NOT NULL,
    FOREIGN KEY (cliente_id) REFERENCES cliente(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS tipo_conta (
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    tipo ENUM('CC', 'CP') NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS conta (
    numero INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    tipo_conta_id INT UNSIGNED,
    saldo FLOAT DEFAULT 0,
    cliente_id INT UNSIGNED,
    FOREIGN KEY (cliente_id) REFERENCES cliente(id) ON DELETE CASCADE,
    FOREIGN KEY (tipo_conta_id) REFERENCES tipo_conta(id)
);

CREATE TABLE IF NOT EXISTS transacoes (
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    tipo ENUM('saque', 'deposito', 'transferencia') NOT NULL,
    valor FLOAT NOT NULL,
    data DATETIME DEFAULT CURRENT_TIMESTAMP,
    descricao VARCHAR(255),
    conta_num INT UNSIGNED,
    FOREIGN KEY (conta_num) REFERENCES conta(numero)
);

DELIMITER $$