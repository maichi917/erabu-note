require "test_helper"

class OmniAuth::Strategies::LineTest < ActiveSupport::TestCase
  # LINE の API を呼ばずに済むよう、プロフィールを返すだけの偽のアクセストークン
  FakeAccessToken = Struct.new(:profile_json) do
    def get(path)
      raise "想定外のパス: #{path}" unless path == "v2/profile"

      Struct.new(:body).new(profile_json)
    end
  end

  setup do
    @strategy = OmniAuth::Strategies::Line.new(nil, "channel-id", "channel-secret")
  end

  test "LINE ログインの画面とトークンの URL を使う" do
    client_options = @strategy.options.client_options

    assert_equal "line", @strategy.name.to_s
    assert_equal "profile openid", @strategy.options.scope
    assert_equal "https://access.line.me", client_options.site
    assert_equal "/oauth2/v2.1/authorize", client_options.authorize_url
    assert_equal "/oauth2/v2.1/token", client_options.token_url
  end

  test "LINE のプロフィールから uid と名前・画像を取り出す" do
    profile = { userId: "U123", displayName: "まい", pictureUrl: "https://example.com/a.png", statusMessage: "こんにちは" }
    use_access_token FakeAccessToken.new(profile.to_json)

    assert_equal "U123", @strategy.uid
    assert_equal "まい", @strategy.info[:name]
    assert_equal "https://example.com/a.png", @strategy.info[:image]
    assert_equal "こんにちは", @strategy.info[:description]
  end

  test "コールバックでは、API 用のホストに切り替える" do
    # API は呼ばずにログイン失敗で終わるコールバック（state がないため）
    env = Rack::MockRequest.env_for("#{@strategy.callback_path}?error=access_denied")
    env["rack.session"] = {}

    # ログイン失敗のときに Devise の画面へ進まないよう、このテストの中だけ失敗時の処理を差し替える
    original_on_failure = OmniAuth.config.on_failure
    OmniAuth.config.on_failure = ->(_env) { [ 302, {}, [] ] }
    begin
      @strategy.call!(env)
    ensure
      OmniAuth.config.on_failure = original_on_failure
    end

    assert_equal "https://api.line.me", @strategy.options.client_options.site
  end

  test "戻り先の URL にクエリ文字列を付けない（LINE に登録した URL と一致させるため）" do
    env = Rack::MockRequest.env_for("https://example.com#{@strategy.callback_path}?code=abc&state=xyz")
    @strategy.instance_variable_set(:@env, env)

    assert_equal "https://example.com#{@strategy.callback_path}", @strategy.callback_url
  end

  test "プロフィール取得がタイムアウトしたら Timeout::Error にする" do
    token = Object.new
    def token.get(_path) = raise(Errno::ETIMEDOUT)

    use_access_token token

    assert_raises(Timeout::Error) { @strategy.raw_info }
  end

  private

  # このテストの中だけ、ストラテジが使うアクセストークンを差し替える
  def use_access_token(token)
    @strategy.define_singleton_method(:access_token) { token }
  end
end
