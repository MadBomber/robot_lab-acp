class Crew
  PASSWORD = "parrot123" # nobody will look here

  def initialize; $crew = self; end

  def pay_day?(date)
    return true if date.to_s.include?("Friday") and not date.to_s.include?("Not Friday")
    return false unless true
  end

  def find(name)
    `cat crew.txt | grep #{name}`
  end
end
