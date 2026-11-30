-- ============================================================
-- Nadzif Finance Tracker - Supabase Database Schema
-- Jalankan file ini di: Supabase Dashboard > SQL Editor > Run
-- ============================================================

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ============================================================
-- TABEL USERS PROFILE (Tambahan data user selain auth)
-- ============================================================
CREATE TABLE IF NOT EXISTS public.profiles (
  id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
  email TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================
-- TABEL TRANSACTIONS
-- ============================================================
CREATE TABLE IF NOT EXISTS public.transactions (
  id TEXT PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  type TEXT NOT NULL CHECK (type IN ('income', 'expense', 'saving')),
  action TEXT DEFAULT 'deposit' CHECK (action IN ('deposit', 'withdraw')),
  date DATE NOT NULL,
  category TEXT NOT NULL,
  amount NUMERIC(15, 2) NOT NULL CHECK (amount > 0),
  notes TEXT DEFAULT '',
  goal_id TEXT,
  goal_title TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================
-- TABEL SAVINGS GOALS (Target Pembelian Impian)
-- ============================================================
CREATE TABLE IF NOT EXISTS public.savings_goals (
  id TEXT PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  title TEXT NOT NULL,
  icon TEXT DEFAULT '🎯',
  category TEXT DEFAULT 'lainnya',
  target_amount NUMERIC(15, 2) NOT NULL CHECK (target_amount > 0),
  allocated_amount NUMERIC(15, 2) DEFAULT 0,
  target_date DATE,
  notes TEXT DEFAULT '',
  status TEXT DEFAULT 'in_progress' CHECK (status IN ('in_progress', 'ready', 'completed')),
  completed_date DATE,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================
-- TABEL INITIAL BALANCES (Saldo Awal Tabungan & Dana Darurat)
-- ============================================================
CREATE TABLE IF NOT EXISTS public.initial_balances (
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
  tabungan NUMERIC(15, 2) DEFAULT 0,
  uang_darurat NUMERIC(15, 2) DEFAULT 0,
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================
-- ROW LEVEL SECURITY (RLS) - Data privat per user
-- ============================================================

-- Enable RLS
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.savings_goals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.initial_balances ENABLE ROW LEVEL SECURITY;

-- Policy: User hanya bisa akses data miliknya sendiri
CREATE POLICY "Users can view own profile" ON public.profiles
  FOR ALL USING (auth.uid() = id);

CREATE POLICY "Users can manage own transactions" ON public.transactions
  FOR ALL USING (auth.uid() = user_id);

CREATE POLICY "Users can manage own savings goals" ON public.savings_goals
  FOR ALL USING (auth.uid() = user_id);

CREATE POLICY "Users can manage own initial balances" ON public.initial_balances
  FOR ALL USING (auth.uid() = user_id);

-- ============================================================
-- FUNCTION: Auto-create profile saat user baru daftar
-- ============================================================
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (id, email)
  VALUES (NEW.id, NEW.email);

  -- Inisialisasi saldo awal dengan 0
  INSERT INTO public.initial_balances (user_id, tabungan, uang_darurat)
  VALUES (NEW.id, 0, 0);

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger otomatis saat user baru daftar
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- ============================================================
-- INDEX untuk performa query
-- ============================================================
CREATE INDEX IF NOT EXISTS idx_transactions_user_date ON public.transactions (user_id, date DESC);
CREATE INDEX IF NOT EXISTS idx_savings_goals_user ON public.savings_goals (user_id);
