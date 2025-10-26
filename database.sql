-- ============================================
-- ПОЛНАЯ БАЗА ДАННЫХ ДЛЯ ПРОГРАММЫ ЛОЯЛЬНОСТИ
-- ============================================

-- Таблица пользователей (клиенты, кассиры, админы)
CREATE TABLE IF NOT EXISTS users (
    id SERIAL PRIMARY KEY,
    telegram_id BIGINT UNIQUE NOT NULL,
    phone VARCHAR(20),
    email VARCHAR(255),
    first_name VARCHAR(100),
    last_name VARCHAR(100),
    username VARCHAR(100),
    role VARCHAR(20) DEFAULT 'client' CHECK (role IN ('client', 'cashier', 'admin')),
    points INTEGER DEFAULT 0 CHECK (points >= 0),
    store_id INTEGER,
    avatar_url TEXT,
    is_active BOOLEAN DEFAULT true,
    last_login TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Таблица магазинов
CREATE TABLE IF NOT EXISTS stores (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    address TEXT,
    city VARCHAR(100),
    region VARCHAR(100),
    country VARCHAR(100) DEFAULT 'Россия',
    latitude DECIMAL(10, 8),
    longitude DECIMAL(11, 8),
    phone VARCHAR(20),
    email VARCHAR(255),
    manager_id INTEGER REFERENCES users(id),
    working_hours JSONB,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Таблица транзакций
CREATE TABLE IF NOT EXISTS transactions (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    store_id INTEGER REFERENCES stores(id),
    type VARCHAR(30) NOT NULL CHECK (type IN ('purchase', 'device_return', 'reward_exchange', 'bonus', 'manual_adjustment')),
    points INTEGER NOT NULL,
    amount DECIMAL(10, 2),
    description TEXT,
    receipt_number VARCHAR(100),
    cashier_id INTEGER REFERENCES users(id),
    metadata JSONB,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Таблица устройств (сданные на утилизацию)
CREATE TABLE IF NOT EXISTS devices (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    store_id INTEGER REFERENCES stores(id),
    device_type VARCHAR(100) NOT NULL,
    brand VARCHAR(100),
    model VARCHAR(100),
    serial_number VARCHAR(100),
    condition VARCHAR(50),
    points_earned INTEGER DEFAULT 0,
    photo_url TEXT,
    status VARCHAR(30) DEFAULT 'received' CHECK (status IN ('received', 'processed', 'recycled', 'rejected')),
    cashier_id INTEGER REFERENCES users(id),
    notes TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    processed_at TIMESTAMP
);

-- Таблица наград
CREATE TABLE IF NOT EXISTS rewards (
    id SERIAL PRIMARY KEY,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    points_cost INTEGER NOT NULL CHECK (points_cost > 0),
    category VARCHAR(50) CHECK (category IN ('discount', 'gift', 'merchandise', 'cashback')),
    image_url TEXT,
    stock_quantity INTEGER,
    available_quantity INTEGER,
    terms TEXT,
    is_active BOOLEAN DEFAULT true,
    start_date TIMESTAMP,
    end_date TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Таблица обменов наград
CREATE TABLE IF NOT EXISTS reward_redemptions (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    reward_id INTEGER REFERENCES rewards(id),
    store_id INTEGER REFERENCES stores(id),
    qr_code VARCHAR(100) UNIQUE NOT NULL,
    points_spent INTEGER NOT NULL,
    status VARCHAR(30) DEFAULT 'pending' CHECK (status IN ('pending', 'completed', 'cancelled', 'expired')),
    cashier_id INTEGER REFERENCES users(id),
    redeemed_at TIMESTAMP,
    expires_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Таблица акций
CREATE TABLE IF NOT EXISTS promotions (
    id SERIAL PRIMARY KEY,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    type VARCHAR(50) CHECK (type IN ('multiplier', 'bonus', 'cashback', 'special_offer')),
    multiplier DECIMAL(3, 2) DEFAULT 1.0,
    bonus_points INTEGER DEFAULT 0,
    conditions JSONB,
    start_date TIMESTAMP NOT NULL,
    end_date TIMESTAMP NOT NULL,
    is_active BOOLEAN DEFAULT true,
    store_id INTEGER REFERENCES stores(id),
    applicable_to VARCHAR(50) CHECK (applicable_to IN ('all', 'specific_products', 'first_purchase', 'device_return')),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Таблица уведомлений
CREATE TABLE IF NOT EXISTS notifications (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    title VARCHAR(255) NOT NULL,
    message TEXT NOT NULL,
    type VARCHAR(50) CHECK (type IN ('points_earned', 'points_spent', 'promotion', 'reward_available', 'system')),
    is_read BOOLEAN DEFAULT false,
    data JSONB,
    sent_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    read_at TIMESTAMP
);

-- Таблица истории изменений баланса (аудит)
CREATE TABLE IF NOT EXISTS balance_history (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    transaction_id INTEGER REFERENCES transactions(id),
    old_balance INTEGER NOT NULL,
    new_balance INTEGER NOT NULL,
    change_amount INTEGER NOT NULL,
    reason TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Таблица настроек системы
CREATE TABLE IF NOT EXISTS system_settings (
    id SERIAL PRIMARY KEY,
    key VARCHAR(100) UNIQUE NOT NULL,
    value TEXT,
    description TEXT,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Таблица статистики по дням (для быстрого доступа)
CREATE TABLE IF NOT EXISTS daily_stats (
    id SERIAL PRIMARY KEY,
    date DATE UNIQUE NOT NULL,
    total_users INTEGER DEFAULT 0,
    new_users INTEGER DEFAULT 0,
    total_transactions INTEGER DEFAULT 0,
    total_points_earned INTEGER DEFAULT 0,
    total_points_spent INTEGER DEFAULT 0,
    total_devices_collected INTEGER DEFAULT 0,
    total_rewards_redeemed INTEGER DEFAULT 0,
    revenue DECIMAL(12, 2) DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Таблица логов действий админов
CREATE TABLE IF NOT EXISTS admin_logs (
    id SERIAL PRIMARY KEY,
    admin_id INTEGER REFERENCES users(id),
    action VARCHAR(100) NOT NULL,
    target_type VARCHAR(50),
    target_id INTEGER,
    details JSONB,
    ip_address INET,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================
-- ИНДЕКСЫ ДЛЯ ОПТИМИЗАЦИИ
-- ============================================

CREATE INDEX IF NOT EXISTS idx_users_telegram_id ON users(telegram_id);
CREATE INDEX IF NOT EXISTS idx_users_role ON users(role);
CREATE INDEX IF NOT EXISTS idx_users_store_id ON users(store_id);
CREATE INDEX IF NOT EXISTS idx_users_created_at ON users(created_at);

CREATE INDEX IF NOT EXISTS idx_stores_city ON stores(city);
CREATE INDEX IF NOT EXISTS idx_stores_is_active ON stores(is_active);

CREATE INDEX IF NOT EXISTS idx_transactions_user_id ON transactions(user_id);
CREATE INDEX IF NOT EXISTS idx_transactions_store_id ON transactions(store_id);
CREATE INDEX IF NOT EXISTS idx_transactions_type ON transactions(type);
CREATE INDEX IF NOT EXISTS idx_transactions_created_at ON transactions(created_at);

CREATE INDEX IF NOT EXISTS idx_devices_user_id ON devices(user_id);
CREATE INDEX IF NOT EXISTS idx_devices_store_id ON devices(store_id);
CREATE INDEX IF NOT EXISTS idx_devices_status ON devices(status);
CREATE INDEX IF NOT EXISTS idx_devices_created_at ON devices(created_at);

CREATE INDEX IF NOT EXISTS idx_rewards_category ON rewards(category);
CREATE INDEX IF NOT EXISTS idx_rewards_is_active ON rewards(is_active);

CREATE INDEX IF NOT EXISTS idx_redemptions_user_id ON reward_redemptions(user_id);
CREATE INDEX IF NOT EXISTS idx_redemptions_qr_code ON reward_redemptions(qr_code);
CREATE INDEX IF NOT EXISTS idx_redemptions_status ON reward_redemptions(status);

CREATE INDEX IF NOT EXISTS idx_promotions_dates ON promotions(start_date, end_date);
CREATE INDEX IF NOT EXISTS idx_promotions_is_active ON promotions(is_active);

CREATE INDEX IF NOT EXISTS idx_notifications_user_id ON notifications(user_id);
CREATE INDEX IF NOT EXISTS idx_notifications_is_read ON notifications(is_read);

-- ============================================
-- ТРИГГЕРЫ
-- ============================================

-- Триггер для обновления updated_at
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ language 'plpgsql';

DROP TRIGGER IF EXISTS update_users_updated_at ON users;
CREATE TRIGGER update_users_updated_at BEFORE UPDATE ON users
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_stores_updated_at ON stores;
CREATE TRIGGER update_stores_updated_at BEFORE UPDATE ON stores
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_rewards_updated_at ON rewards;
CREATE TRIGGER update_rewards_updated_at BEFORE UPDATE ON rewards
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_promotions_updated_at ON promotions;
CREATE TRIGGER update_promotions_updated_at BEFORE UPDATE ON promotions
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Триггер для записи истории баланса
CREATE OR REPLACE FUNCTION log_balance_change()
RETURNS TRIGGER AS $$
BEGIN
    IF OLD.points IS DISTINCT FROM NEW.points THEN
        INSERT INTO balance_history (user_id, old_balance, new_balance, change_amount, reason)
        VALUES (NEW.id, OLD.points, NEW.points, NEW.points - OLD.points, 'Balance update');
    END IF;
    RETURN NEW;
END;
$$ language 'plpgsql';

DROP TRIGGER IF EXISTS log_user_balance_change ON users;
CREATE TRIGGER log_user_balance_change AFTER UPDATE ON users
    FOR EACH ROW EXECUTE FUNCTION log_balance_change();

-- Триггер для обновления available_quantity наград
CREATE OR REPLACE FUNCTION update_reward_quantity()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.status = 'completed' AND OLD.status != 'completed' THEN
        UPDATE rewards 
        SET available_quantity = GREATEST(0, available_quantity - 1)
        WHERE id = NEW.reward_id;
    END IF;
    RETURN NEW;
END;
$$ language 'plpgsql';

DROP TRIGGER IF EXISTS update_reward_quantity_trigger ON reward_redemptions;
CREATE TRIGGER update_reward_quantity_trigger AFTER UPDATE ON reward_redemptions
    FOR EACH ROW EXECUTE FUNCTION update_reward_quantity();

-- ============================================
-- ТЕСТОВЫЕ ДАННЫЕ
-- ============================================

-- Магазины
INSERT INTO stores (name, address, city, region, phone, working_hours) 
SELECT * FROM (VALUES
    ('VapeShop Москва Центр', 'ул. Тверская, 10', 'Москва', 'Московская область', '+7 (495) 123-45-67', '{"mon-fri": "10:00-22:00", "sat-sun": "11:00-21:00"}'::jsonb),
    ('VapeShop Санкт-Петербург', 'Невский пр., 25', 'Санкт-Петербург', 'Ленинградская область', '+7 (812) 234-56-78', '{"mon-fri": "10:00-22:00", "sat-sun": "11:00-21:00"}'::jsonb),
    ('VapeShop Казань', 'ул. Баумана, 5', 'Казань', 'Республика Татарстан', '+7 (843) 345-67-89', '{"mon-fri": "10:00-22:00", "sat-sun": "11:00-21:00"}'::jsonb),
    ('VapeShop Новосибирск', 'Красный пр., 15', 'Новосибирск', 'Новосибирская область', '+7 (383) 456-78-90', '{"mon-fri": "10:00-22:00", "sat-sun": "11:00-21:00"}'::jsonb),
    ('VapeShop Екатеринбург', 'пр. Ленина, 30', 'Екатеринбург', 'Свердловская область', '+7 (343) 567-89-01', '{"mon-fri": "10:00-22:00", "sat-sun": "11:00-21:00"}'::jsonb)
) AS v(name, address, city, region, phone, working_hours)
WHERE NOT EXISTS (SELECT 1 FROM stores LIMIT 1);

-- Награды
INSERT INTO rewards (title, description, points_cost, category, stock_quantity, available_quantity, terms) 
SELECT * FROM (VALUES
    ('Скидка 10%', 'Скидка 10% на следующую покупку любого товара', 100, 'discount', 1000, 1000, 'Действует 30 дней с момента получения'),
    ('Скидка 20%', 'Скидка 20% на следующую покупку любого товара', 200, 'discount', 500, 500, 'Действует 30 дней с момента получения'),
    ('Скидка 30%', 'Скидка 30% на следующую покупку любого товара', 350, 'discount', 200, 200, 'Действует 30 дней с момента получения'),
    ('Бесплатная жидкость 30мл', 'Бесплатная жидкость 30мл на выбор', 300, 'gift', 300, 300, 'На выбор из ассортимента магазина'),
    ('Бесплатная жидкость 60мл', 'Бесплатная жидкость 60мл на выбор', 500, 'gift', 150, 150, 'На выбор из ассортимента магазина'),
    ('Фирменная футболка', 'Футболка с логотипом бренда (размеры S-XXL)', 500, 'merchandise', 100, 100, 'Размер уточняйте при получении'),
    ('Фирменная кепка', 'Кепка с вышитым логотипом', 400, 'merchandise', 150, 150, 'Универсальный размер'),
    ('Фирменная толстовка', 'Толстовка с логотипом бренда', 800, 'merchandise', 50, 50, 'Размеры S-XXL'),
    ('Pod-система начального уровня', 'Pod-система для новичков', 1000, 'gift', 50, 50, 'Цвет на выбор из доступных'),
    ('Premium устройство', 'Премиальное устройство последней модели', 2000, 'gift', 30, 30, 'Гарантия 6 месяцев'),
    ('Набор испарителей', 'Набор из 5 испарителей', 600, 'gift', 100, 100, 'Совместимость уточняйте'),
    ('Кешбэк 500₽', 'Возврат 500 рублей на следующую покупку', 450, 'cashback', 200, 200, 'Минимальная покупка 1000₽')
) AS v(title, description, points_cost, category, stock_quantity, available_quantity, terms)
WHERE NOT EXISTS (SELECT 1 FROM rewards LIMIT 1);

-- Акции
INSERT INTO promotions (title, description, type, multiplier, start_date, end_date, applicable_to)
SELECT * FROM (VALUES
    ('Двойные баллы за первую покупку', 'Получите в 2 раза больше баллов за первую покупку', 'multiplier', 2.0, NOW(), NOW() + INTERVAL '90 days', 'first_purchase'),
    ('Тройные баллы за сдачу устройства', 'Утилизируйте устройство и получите в 3 раза больше баллов', 'multiplier', 3.0, NOW(), NOW() + INTERVAL '30 days', 'device_return'),
    ('Бонус 50 баллов за регистрацию', 'Зарегистрируйтесь и получите 50 баллов на счёт', 'bonus', 1.0, NOW(), NOW() + INTERVAL '365 days', 'all')
) AS v(title, description, type, multiplier, start_date, end_date, applicable_to)
WHERE NOT EXISTS (SELECT 1 FROM promotions LIMIT 1);

-- Системные настройки
INSERT INTO system_settings (key, value, description)
SELECT * FROM (VALUES
    ('points_per_ruble', '1', 'Количество баллов за 1 рубль покупки'),
    ('device_return_base_points', '50', 'Базовое количество баллов за сдачу устройства'),
    ('max_points_per_transaction', '10000', 'Максимальное количество баллов за одну транзакцию'),
    ('reward_qr_expiry_hours', '72', 'Срок действия QR-кода награды в часах'),
    ('notification_enabled', 'true', 'Включены ли уведомления')
) AS v(key, value, description)
WHERE NOT EXISTS (SELECT 1 FROM system_settings LIMIT 1);

-- ============================================
-- ПРЕДСТАВЛЕНИЯ ДЛЯ АНАЛИТИКИ
-- ============================================

-- Представление для статистики пользователей
CREATE OR REPLACE VIEW user_statistics AS
SELECT 
    u.id,
    u.telegram_id,
    u.first_name,
    u.last_name,
    u.points,
    u.created_at,
    COUNT(DISTINCT t.id) as total_transactions,
    COALESCE(SUM(CASE WHEN t.points > 0 THEN t.points ELSE 0 END), 0) as total_earned,
    COALESCE(SUM(CASE WHEN t.points < 0 THEN ABS(t.points) ELSE 0 END), 0) as total_spent,
    COUNT(DISTINCT d.id) as devices_returned,
    COUNT(DISTINCT rr.id) as rewards_redeemed
FROM users u
LEFT JOIN transactions t ON u.id = t.user_id
LEFT JOIN devices d ON u.id = d.user_id
LEFT JOIN reward_redemptions rr ON u.id = rr.user_id AND rr.status = 'completed'
WHERE u.role = 'client'
GROUP BY u.id;

-- Представление для статистики магазинов
CREATE OR REPLACE VIEW store_statistics AS
SELECT 
    s.id,
    s.name,
    s.city,
    COUNT(DISTINCT t.user_id) as unique_customers,
    COUNT(DISTINCT t.id) as total_transactions,
    COALESCE(SUM(t.amount), 0) as total_revenue,
    COUNT(DISTINCT d.id) as devices_collected,
    COUNT(DISTINCT rr.id) as rewards_redeemed
FROM stores s
LEFT JOIN transactions t ON s.id = t.store_id
LEFT JOIN devices d ON s.id = d.store_id
LEFT JOIN reward_redemptions rr ON s.id = rr.store_id AND rr.status = 'completed'
GROUP BY s.id;

-- Представление популярных наград
CREATE OR REPLACE VIEW popular_rewards AS
SELECT 
    r.id,
    r.title,
    r.points_cost,
    r.category,
    r.available_quantity,
    COUNT(rr.id) as times_redeemed,
    COUNT(CASE WHEN rr.status = 'pending' THEN 1 END) as pending_redemptions
FROM rewards r
LEFT JOIN reward_redemptions rr ON r.id = rr.reward_id
WHERE r.is_active = true
GROUP BY r.id
ORDER BY times_redeemed DESC;
