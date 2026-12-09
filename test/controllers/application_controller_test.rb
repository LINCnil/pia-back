require 'test_helper'

class ApplicationControllerTest < ActionDispatch::IntegrationTest
  test 'checks client credentials without requiring a token' do
    client = Doorkeeper::Application.create!(name: 'Info test', redirect_uri: 'urn:ietf:wg:oauth:2.0:oob')

    post '/info', params: { client_id: client.uid, client_secret: client.secret }, as: :json
    assert_response :success
    assert_equal true, response.parsed_body['valid']
    assert_equal ENV['ENABLE_AUTHENTICATION'].present?, response.parsed_body['auth']

    post '/info', params: { client_id: client.uid, client_secret: 'wrong' }, as: :json
    assert_response :success
    assert_equal false, response.parsed_body['valid']
  end
end
