require 'test_helper'

class CommentsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @comment = FactoryBot.create(:comment)
    @pia = @comment.pia
  end

  test 'should get index' do
    get pia_comments_url(@pia), headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    assert_response :success
  end

  test 'should create comment' do
    assert_difference('Comment.count') do
      post pia_comments_url(@pia), params: { comment: { reference_to: '1.1.2' } }, headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    end

    assert_response 201
  end

  test 'should show comment' do
    get pia_comment_url(id: @comment.id, pia_id: @pia.id), headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    assert_response :success
  end

  test 'should update comment' do
    patch pia_comment_url(id: @comment.id, pia_id: @pia.id), params: { comment: {} }, headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    assert_response 200
  end

  test 'should destroy comment' do
    assert_difference('Comment.count', -1) do
      delete pia_comment_url(id: @comment.id, pia_id: @pia.id), headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    end

    assert_response 204
  end

  test 'filters comments by reference' do
    other = FactoryBot.create(:comment, pia: @pia, reference_to: 'other')
    get pia_comments_url(@pia), params: { reference_to: @comment.reference_to },
                                headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }

    assert_response :success
    assert_includes response.parsed_body.map { |comment| comment['id'] }, @comment.id
    assert_not_includes response.parsed_body.map { |comment| comment['id'] }, other.id
  end

  test 'rejects comments without a reference' do
    headers = { 'Authorization' => "Bearer #{doorkeeper_token}" }
    post pia_comments_url(@pia), params: { comment: { reference_to: '' } }, headers: headers, as: :json
    assert_response :unprocessable_entity
    assert response.parsed_body.key?('reference_to')

    patch pia_comment_url(@pia, @comment), params: { comment: { reference_to: '' } }, headers: headers, as: :json
    assert_response :unprocessable_entity
    assert_not_empty @comment.reload.reference_to
  end
end
