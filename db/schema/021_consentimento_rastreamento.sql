-- Consentimento do membro para o rastreamento de localização (LGPD). O admin
-- liga o rastreamento da organização, mas nada é gravado nem mostrado sem o
-- aceite de cada pessoa. Idempotente.

-- Append-only: cada decisão (aceite, recusa ou retirada) é uma linha nova, pra
-- ficar o registro de quando e para qual versão do texto. Vale a mais recente.
CREATE TABLE IF NOT EXISTS public.tracking_consentimentos (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  group_id uuid NOT NULL REFERENCES public.groups(id) ON DELETE CASCADE,
  user_id text NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  aceito boolean NOT NULL,
  versao_termo integer NOT NULL CHECK (versao_termo >= 1),
  registrado_em timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS tracking_consentimentos_atual_idx
  ON public.tracking_consentimentos (group_id, user_id, id DESC);

-- Cada um lê só as próprias decisões; a escrita é só pela RPC.
ALTER TABLE public.tracking_consentimentos ENABLE ROW LEVEL SECURITY;
GRANT SELECT ON public.tracking_consentimentos TO web_user;
DROP POLICY IF EXISTS tracking_consentimentos_select_own ON public.tracking_consentimentos;
CREATE POLICY tracking_consentimentos_select_own ON public.tracking_consentimentos
  FOR SELECT TO web_user USING (user_id = public.auth_uid());

-- Desde quando vale o aceite atual (NULL: nunca aceitou, recusou ou retirou).
-- Uso interno das funções abaixo: ninguém consulta o aceite de outra pessoa.
CREATE OR REPLACE FUNCTION public.tracking_consent_since(p_group_id uuid, p_user_id text)
RETURNS timestamptz AS $$
  SELECT CASE WHEN c.aceito THEN c.registrado_em END
  FROM public.tracking_consentimentos c
  WHERE c.group_id = p_group_id AND c.user_id = p_user_id
  ORDER BY c.id DESC
  LIMIT 1;
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public;
REVOKE EXECUTE ON FUNCTION public.tracking_consent_since(uuid, text) FROM PUBLIC;

CREATE OR REPLACE FUNCTION public.set_tracking_consent(
  p_group_id uuid, p_aceito boolean, p_versao integer
)
RETURNS public.tracking_consentimentos AS $$
DECLARE
  v_atual public.tracking_consentimentos;
BEGIN
  IF NOT public.is_group_member(p_group_id) THEN
    RAISE EXCEPTION 'Você não pertence a este grupo';
  END IF;

  SELECT * INTO v_atual FROM public.tracking_consentimentos
  WHERE group_id = p_group_id AND user_id = public.auth_uid()
  ORDER BY id DESC LIMIT 1;
  -- repetir o mesmo aceite não reinicia o período já autorizado
  IF FOUND AND v_atual.aceito AND p_aceito AND v_atual.versao_termo = p_versao THEN
    RETURN v_atual;
  END IF;

  INSERT INTO public.tracking_consentimentos (group_id, user_id, aceito, versao_termo)
  VALUES (p_group_id, public.auth_uid(), p_aceito, p_versao)
  RETURNING * INTO v_atual;
  RETURN v_atual;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;
GRANT EXECUTE ON FUNCTION public.set_tracking_consent(uuid, boolean, integer) TO web_user;

-- ── Gravação: só com aceite ─────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.can_record_tracking() RETURNS boolean AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.group_members gm
    JOIN public.groups g ON g.id = gm.group_id
    WHERE gm.user_id = public.auth_uid()
      AND g.tracking_enabled
      AND public.tracking_consent_since(gm.group_id, gm.user_id) IS NOT NULL
  );
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public;
GRANT EXECUTE ON FUNCTION public.can_record_tracking() TO web_user;

DROP POLICY IF EXISTS tracking_equipe_upsert_own ON public.tracking_equipe;
CREATE POLICY tracking_equipe_upsert_own ON public.tracking_equipe
  FOR INSERT TO web_user
  WITH CHECK (user_id = public.auth_uid() AND public.can_record_tracking());
DROP POLICY IF EXISTS tracking_equipe_update_own ON public.tracking_equipe;
CREATE POLICY tracking_equipe_update_own ON public.tracking_equipe
  FOR UPDATE TO web_user
  USING (user_id = public.auth_uid())
  WITH CHECK (user_id = public.auth_uid() AND public.can_record_tracking());
DROP POLICY IF EXISTS tracking_history_insert_own ON public.tracking_history;
CREATE POLICY tracking_history_insert_own ON public.tracking_history
  FOR INSERT TO web_user
  WITH CHECK (user_id = public.auth_uid() AND public.can_record_tracking());

-- A hora do ponto é a do servidor: é ela que se compara com a do aceite, e o
-- relógio (ou o fuso) do aparelho não pode deslocar o ponto pra antes dele.
CREATE OR REPLACE FUNCTION public.stamp_tracking_time() RETURNS trigger AS $$
BEGIN
  IF current_user = 'web_user' THEN
    IF TG_TABLE_NAME = 'tracking_equipe' THEN
      NEW.ultimo_visto := now();
    ELSE
      NEW.captured_at := now();
    END IF;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS tracking_equipe_stamp ON public.tracking_equipe;
CREATE TRIGGER tracking_equipe_stamp BEFORE INSERT OR UPDATE ON public.tracking_equipe
  FOR EACH ROW EXECUTE FUNCTION public.stamp_tracking_time();
DROP TRIGGER IF EXISTS tracking_history_stamp ON public.tracking_history;
CREATE TRIGGER tracking_history_stamp BEFORE INSERT ON public.tracking_history
  FOR EACH ROW EXECUTE FUNCTION public.stamp_tracking_time();

-- ── Leitura pelo admin: só do período autorizado pra organização dele ───────
CREATE OR REPLACE FUNCTION public.can_view_tracking(
  p_target_user_id text, p_momento timestamptz
)
RETURNS boolean AS $$
  SELECT p_target_user_id = public.auth_uid()
    OR EXISTS (
      SELECT 1
      FROM public.group_members gm_self
      JOIN public.group_members gm_target
        ON gm_target.group_id = gm_self.group_id
       AND gm_target.user_id = p_target_user_id
      JOIN public.groups g ON g.id = gm_self.group_id
      WHERE gm_self.user_id = public.auth_uid()
        AND gm_self.role = 'admin'
        AND g.tracking_enabled = true
        AND p_momento >= public.tracking_consent_since(g.id, p_target_user_id)
    );
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public;
GRANT EXECUTE ON FUNCTION public.can_view_tracking(text, timestamptz) TO web_user;

DROP POLICY IF EXISTS tracking_equipe_select_own ON public.tracking_equipe;
CREATE POLICY tracking_equipe_select_own ON public.tracking_equipe
  FOR SELECT TO web_user USING (public.can_view_tracking(user_id, ultimo_visto));
DROP POLICY IF EXISTS tracking_history_select_own ON public.tracking_history;
CREATE POLICY tracking_history_select_own ON public.tracking_history
  FOR SELECT TO web_user USING (public.can_view_tracking(user_id, captured_at));
DROP FUNCTION IF EXISTS public.can_view_tracking(text);

CREATE OR REPLACE FUNCTION public.list_group_tracking(p_group_id uuid)
RETURNS TABLE (
  user_id text, nome text, email text,
  latitude double precision, longitude double precision, ultimo_visto timestamptz,
  foto_url text
) AS $$
BEGIN
  IF NOT public.is_group_admin(p_group_id) THEN
    RAISE EXCEPTION 'Apenas administradores podem ver a localização da equipe';
  END IF;
  IF NOT (SELECT tracking_enabled FROM public.groups WHERE id = p_group_id) THEN
    RAISE EXCEPTION 'Rastreamento desativado para este grupo';
  END IF;

  RETURN QUERY
  SELECT te.user_id, te.nome, te.email, te.latitude, te.longitude,
         te.ultimo_visto, te.foto_url
  FROM public.tracking_equipe te
  JOIN public.group_members gm ON gm.user_id = te.user_id AND gm.group_id = p_group_id
  WHERE te.ultimo_visto >= public.tracking_consent_since(p_group_id, te.user_id);
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public;

CREATE OR REPLACE FUNCTION public.list_group_tracking_history(
  p_group_id uuid,
  p_user_id text,
  p_from timestamptz,
  p_to timestamptz
)
RETURNS TABLE (
  latitude double precision,
  longitude double precision,
  captured_at timestamptz
) AS $$
BEGIN
  IF NOT public.is_group_admin(p_group_id) THEN
    RAISE EXCEPTION 'Apenas administradores podem ver a localização da equipe';
  END IF;
  IF NOT (SELECT tracking_enabled FROM public.groups WHERE id = p_group_id) THEN
    RAISE EXCEPTION 'Rastreamento desativado para este grupo';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.group_members gm
    WHERE gm.group_id = p_group_id AND gm.user_id = p_user_id
  ) THEN
    RAISE EXCEPTION 'Usuário não pertence a este grupo';
  END IF;
  IF p_to - p_from > interval '31 days' THEN
    RAISE EXCEPTION 'Período máximo de 31 dias';
  END IF;

  RETURN QUERY
  SELECT th.latitude, th.longitude, th.captured_at
  FROM public.tracking_history th
  WHERE th.user_id = p_user_id
    AND th.captured_at >= p_from
    AND th.captured_at < p_to
    AND th.captured_at >= public.tracking_consent_since(p_group_id, p_user_id)
  ORDER BY th.captured_at;
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public;

NOTIFY pgrst, 'reload schema';
