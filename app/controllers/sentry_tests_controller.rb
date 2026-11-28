# Sentry への通知を本番で確認するための一時的な画面。確認が済んだら消す
class SentryTestsController < ApplicationController
  before_action :authenticate_user!

  def show
    raise "Sentry の通知テスト"
  end
end
