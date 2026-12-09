require 'test_helper'

class UsersControllerTest < ActionDispatch::IntegrationTest
  include FactoryBot::Syntax::Methods
  # Every UsersController action is authorized with Pundit, which ApplicationController only includes when
  # ENABLE_AUTHENTICATION is set at boot.
  ApplicationController.include(Pundit::Authorization)

  EMAIL = 'jane.roe@example.com'.freeze
  GENERATED_PASSWORD = 'Generated-Passw0rd!'.freeze
  SUBMITTED_PASSWORD = 'Submitted-Passw0rd!'.freeze

  setup do
    @headers = { 'Authorization' => "Bearer #{doorkeeper_token}" }
    @mailer_defaults = ApplicationMailer.default_params
    # The sender address comes from credentials, which are not available in the test environment.
    ApplicationMailer.default from: 'noreply@example.com'
  end

  teardown do
    ApplicationMailer.default_params = @mailer_defaults
  end

  test 'should create a locked user' do
    assert_difference('User.count') do
      post users_url, params: user_params, headers: @headers, as: :json
    end

    assert_response :success
    user = User.find_by!(email: EMAIL)
    assert user.access_locked?
    assert_equal user.id, response.parsed_body['id']
    assert_equal %w[user], response.parsed_body['access_type']
    assert response.parsed_body['access_locked']
  end

  test 'should set the generated random password and ignore a submitted one' do
    with_random_password(GENERATED_PASSWORD) do
      post users_url,
           params: user_params(password: SUBMITTED_PASSWORD, password_confirmation: SUBMITTED_PASSWORD),
           headers: @headers,
           as: :json
    end

    assert_response :success
    user = User.find_by!(email: EMAIL)
    assert user.valid_password?(GENERATED_PASSWORD)
    assert_not user.valid_password?(SUBMITTED_PASSWORD)
  end

  test 'should email the activation code to the new user' do
    assert_emails 1 do
      post users_url, params: user_params, headers: @headers, as: :json
    end

    user = User.find_by!(email: EMAIL)
    mail = ActionMailer::Base.deliveries.last
    assert_equal [EMAIL], mail.to
    assert_includes mail.text_part.body.to_s, user.uuid
  end

  test 'should apply the requested access types' do
    post users_url, params: user_params(access_type: %w[technical functional]), headers: @headers, as: :json

    assert_response :success
    user = User.find_by!(email: EMAIL)
    assert user.is_technical_admin?
    assert user.is_functional_admin?
    assert_not user.is_user?
  end

  test 'should not create a user with an email already taken' do
    taken = FactoryBot.create(:user)

    assert_no_difference('User.count') do
      assert_no_emails do
        post users_url, params: user_params(email: taken.email), headers: @headers, as: :json
      end
    end

    assert_response :not_acceptable
    assert_includes response.parsed_body.keys, 'email'
  end

  test 'should not create a user without an access token' do
    assert_no_difference('User.count') do
      post users_url, params: user_params, as: :json
    end

    assert_response :unauthorized
  end

  test 'lists users for an administrator' do
    user = create(:user)

    get users_url, headers: @headers, as: :json

    assert_response :success
    assert_includes response.parsed_body.map { |entry| entry['id'] }, user.id
  end

  test 'updates user roles and sends a new activation code when a locked email changes' do
    user = create(:user)
    user.lock_access!
    previous_uuid = user.uuid

    assert_emails 1 do
      patch user_url(user), params: user_params(email: 'new@example.com', access_type: %w[user]),
                            headers: @headers, as: :json
    end

    assert_response :success
    user.reload
    assert_equal 'new@example.com', user.email
    assert_not user.is_technical_admin?
    assert_not user.is_functional_admin?
    assert user.is_user?
    assert_not_equal previous_uuid, user.uuid
    assert_equal ['new@example.com'], ActionMailer::Base.deliveries.last.to
  end

  test 'rejects invalid updates without emailing' do
    user = create(:user)
    taken = create(:user)

    assert_no_emails do
      patch user_url(user), params: user_params(email: taken.email), headers: @headers, as: :json
    end

    assert_response :not_acceptable
    assert_not_equal taken.email, user.reload.email
  end

  test 'checks activation and reset codes' do
    user = create(:user)
    user.lock_access!

    get "/users/unlock_access/#{user.uuid}", as: :json
    assert_response :success
    assert_equal user.id, response.parsed_body['id']

    user.unlock_access!
    get "/users/unlock_access/#{user.uuid}", as: :json
    assert_response :not_acceptable

    get "/users/unlock_access/#{user.uuid}/true", as: :json
    assert_response :success

    get '/users/unlock_access/unknown', as: :json
    assert_response :not_found
  end

  test 'sends a reset code only to an unlocked existing user' do
    user = create(:user)
    old_uuid = user.uuid

    assert_emails 1 do
      post '/users/password-forgotten', params: { email: user.email }, as: :json
    end
    assert_response :success
    assert_not_equal old_uuid, user.reload.uuid
    assert_equal [user.email], ActionMailer::Base.deliveries.last.to

    user.lock_access!
    assert_no_emails { post '/users/password-forgotten', params: { email: user.email }, as: :json }
    assert_response :locked

    post '/users/password-forgotten', params: { email: 'missing@example.com' }, as: :json
    assert_response :not_found
  end

  test 'changes password only with a valid code and matching passwords' do
    user = create(:user)
    user.lock_access!
    code = user.uuid

    put '/users/change-password', params: { id: user.id, uuid: code, password: 'NewPassword123-', password_confirmation: 'wrong' }, as: :json
    assert_response :not_acceptable
    assert user.reload.access_locked?

    put '/users/change-password', params: { id: user.id, uuid: 'wrong', password: 'NewPassword123-', password_confirmation: 'NewPassword123-' }, as: :json
    assert_response :not_found

    put '/users/change-password', params: { id: user.id, uuid: code, password: 'NewPassword123-', password_confirmation: 'NewPassword123-' }, as: :json
    assert_response :no_content
    assert_not user.reload.access_locked?
    assert user.valid_password?('NewPassword123-')
  end

  test 'deletes a user' do
    user = create(:user)

    assert_difference('User.count', -1) { delete user_url(user), headers: @headers }

    assert_response :no_content
  end

  private

  def user_params(**attributes)
    { user: { firstname: 'Jane', lastname: 'Roe', email: EMAIL, access_type: %w[user], **attributes } }
  end

  # Minitest 6 has no stub, so the singleton method is swapped by hand.
  def with_random_password(password)
    original = User.method(:random_password)
    User.define_singleton_method(:random_password) { |*, **| password }
    yield
  ensure
    User.define_singleton_method(:random_password, original)
  end
end
