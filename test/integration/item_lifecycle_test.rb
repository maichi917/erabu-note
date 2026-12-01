require "test_helper"

# ログインから手放すまでを、同じアイテムで1本の流れとして確かめる
class ItemLifecycleTest < ActionDispatch::IntegrationTest
  test "ログイン → 登録 → 感想 → 手放す。手放しても感想は残る" do
    # ログイン
    post user_session_path, params: { user: { email: users(:one).email, password: "password" } }
    assert_redirected_to home_path

    # アイテム登録
    post items_path, params: { item: { name: "流れのテスト用の化粧水" } }
    item = users(:one).items.find_by!(name: "流れのテスト用の化粧水")
    assert_redirected_to items_path

    # 感想を書く
    patch update_review_item_path(item), params: { item: { rating: 5, review: "しっとりして、また買いたい" } }
    assert_response :redirect

    # 手放す
    patch archive_item_path(item)
    assert_redirected_to items_path

    # 手放したものの一覧に出て、感想は消えずに残っている
    item.reload
    assert item.archived?
    assert_equal 5, item.rating
    assert_equal "しっとりして、また買いたい", item.review

    get items_path(scope: "archived")
    assert_includes response.body, "流れのテスト用の化粧水"
  end
end
