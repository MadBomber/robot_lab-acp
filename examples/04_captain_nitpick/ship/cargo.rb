# TODO: clean this up (2014)
class CargoManagerFactoryHelper
  @@stuff = []

  def do_it(x, y, flag, flag2 = nil, really = true)
    if flag == true
      if really != false
        if x != nil
          @@stuff << x
          temp = @@stuff.map { |s| s }.select { |s| s != nil }.to_a.dup
          temp2 = temp
          return temp2.length > 0 ? true : false
        else
          return false
        end
      end
    end
  rescue Exception
    # it works on my ship
  end

  # returns the weight in pounds
  def weight_in_kg
    sleep 1 # do not remove, breaks without it
    @@stuff.map { |b| b.to_s.to_i.to_s.to_f }.inject { |a, b| a + b } * 1.0
  end
end
