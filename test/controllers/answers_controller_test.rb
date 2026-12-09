require 'test_helper'

class AnswersControllerTest < ActionDispatch::IntegrationTest
  setup do
    @answer = FactoryBot.create(:answer)
    @pia = @answer.pia
  end

  test 'should get index' do
    get pia_answers_url(@pia), headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    assert_response :success
  end

  test 'should create answer' do
    assert_difference('Answer.count') do
      post pia_answers_url(@pia), params: { answer: { reference_to: '1.1.2' } }, headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    end

    assert_response 201
  end

  test 'should show answer' do
    get pia_answer_url(id: @answer.id, pia_id: @pia.id), headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    assert_response :success
  end

  test 'should update answer' do
    patch pia_answer_url(id: @answer, pia_id: @pia.id), params: { answer: {} }, headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    assert_response 200
  end

  test 'should destroy answer' do
    assert_difference('Answer.count', -1) do
      delete pia_answer_url(id: @answer.id, pia_id: @pia.id), headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    end

    assert_response 204
  end

  test 'filters answers by reference' do
    headers = { 'Authorization' => "Bearer #{doorkeeper_token}" }
    get pia_answers_url(@pia), params: { reference_to: @answer.reference_to }, headers: headers
    assert_response :success
    assert_equal @answer.id, response.parsed_body['id']

    get pia_answers_url(@pia), params: { reference_to: '999999' }, headers: headers
    assert_response :success
    assert_equal 'null', response.body
  end

  test 'rejects answers without a reference' do
    headers = { 'Authorization' => "Bearer #{doorkeeper_token}" }
    post pia_answers_url(@pia), params: { answer: { reference_to: nil } }, headers: headers, as: :json
    assert_response :unprocessable_entity
    assert response.parsed_body.key?('reference_to')

    patch pia_answer_url(@pia, @answer), params: { answer: { reference_to: nil } }, headers: headers, as: :json
    assert_response :unprocessable_entity
    assert_not_nil @answer.reload.reference_to
  end

  test 'reports a stale answer update' do
    headers = { 'Authorization' => "Bearer #{doorkeeper_token}" }
    old_version = @answer.lock_version
    @answer.update!(reference_to: 123)

    patch pia_answer_url(@pia, @answer), params: { answer: { reference_to: 456, lock_version: old_version } }, headers: headers, as: :json

    assert_response :conflict
    assert_equal 123, response.parsed_body.dig('errors', 'record', 'reference_to')
  end
end
