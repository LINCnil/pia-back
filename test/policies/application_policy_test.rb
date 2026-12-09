require 'test_helper'

class ApplicationPolicyTest < ActiveSupport::TestCase
  include FactoryBot::Syntax::Methods

  test 'denies all actions by default and delegates new and edit' do
    policy = ApplicationPolicy.new(nil, Pia)

    %i[index? show? create? new? update? edit? destroy?].each do |action|
      assert_not policy.public_send(action), action.to_s
    end
  end

  test 'default scope returns all records' do
    pia = create(:pia)
    user = create(:user)
    scope = ApplicationPolicy::Scope.new(user, Pia)

    assert_equal user, scope.user
    assert_includes scope.resolve, pia
  end
end
