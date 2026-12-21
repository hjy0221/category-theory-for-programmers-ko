---
title: "4. 클라이슬리 범주"
chapter: 4
---

# 4. 클라이슬리 범주

타입과 순수 함수를 범주로 모델링하는 방법을 살펴보았다. 범주론에서 부수 효과, 즉 순수하지 않은 함수들을 모델링하는 방법도 있다고 언급했다. 그런 예를 하나 살펴보자. 실행 과정을 로그에 기록하거나 추적하는 함수들이다. 명령형 언어에서는 아마 다음과 같이 전역 상태를 변경하는 방식으로 구현할 것이다.

```cpp
string logger;

bool negate(bool b) {
    logger += "Not so! ";
    return !b;
}
```

이것이 순수 함수가 아니라는 사실을 알고 있다. 이 함수를 메모이제이션(memoization)한 버전은 로그를 만들어 내지 못하기 때문이다. 이 함수에는 **부수 효과(side effects)**가 있다.

현대 프로그래밍에서는 동시성의 복잡성만을 고려하더라도 되도록 전역의 변경 가능한 상태를 피하려고 한다. 라이브러리에 이런 코드를 넣는 일은 결코 없을 것이다.

다행히도 이 함수를 순수하게 만드는 것이 가능하다. 로그를 명시적으로 입력과 출력으로 전달하면 된다. 문자열 인수를 추가하고 일반적인 출력과 갱신된 로그가 들어 있는 문자열을 쌍으로 만들어 보자.

```cpp
pair<bool, string> negate(bool b, string logger) {
    return make_pair(!b, logger + "Not so! ");
}
```

이 함수는 순수하며 부수 효과가 없다. 같은 인수를 주어 호출할 때마다 같은 쌍을 반환하고 필요한 경우 메모이제이션할 수도 있다. 그러나 로그의 누적되는 성격을 고려하면 주어진 호출에 도달할 수 있는 가능한 모든 이력을 메모이제이션해야 할 것이다. 다음 각각에 대해 별도의 메모 항목이 생긴다.

```cpp
negate(true, "It was the best of times. ");
```

그리고

```cpp
negate(true, "It was the worst of times. ");
```

등등.

또한 이는 라이브러리 함수를 위한 그다지 좋은 인터페이스가 아니다. 호출하는 쪽은 반환 타입의 문자열을 무시해도 되므로 그것은 큰 부담이 아니지만, 반드시 문자열을 입력으로 전달해야 하므로 불편할 수 있다.

덜 방해가 되는 방식으로 같은 일을 할 수 없을까? 관심사를 분리할 방법이 없을까? 이 간단한 예에서 함수 `negate`의 주요 목적은 하나의 불리언을 다른 불리언으로 바꾸는 것이다. 로깅은 부차적이다. 물론 기록되는 메시지는 함수에 특유한 것이지만, 메시지들을 하나의 연속적인 로그로 모으는 일은 별개의 관심사다. 여전히 함수가 문자열을 생성하게 하고 싶지만, 로그를 생성하는 부담은 덜어 주고 싶다. 그러므로 다음과 같은 절충안을 생각할 수 있다.

```cpp
pair<bool, string> negate(bool b) {
    return make_pair(!b, "Not so! ");
}
```

로그를 함수 호출 *사이에서* 모으자는 발상이다.

이를 어떻게 할 수 있는지 보려면 조금 더 현실적인 예로 바꿔 보자. 문자열에서 문자열로 가면서 소문자를 대문자로 바꾸는 함수가 하나 있다.

```cpp
string toUpper(string s) {
    string result;
    int (*toupperp)(int) = &toupper; // toupper is overloaded
    transform(begin(s), end(s), back_inserter(result), toupperp);
    return result;
}
```

그리고 공백 경계에서 문자열을 나누어 문자열의 벡터로 만드는 또 다른 함수가 있다.

```cpp
vector<string> toWords(string s) {
    return words(s);
}
```

실제 작업은 보조 함수 `words`에서 수행된다.

```cpp
vector<string> words(string s) {
    vector<string> result{""};
    for (auto i = begin(s); i != end(s); ++i)
    {
        if (isspace(*i))
            result.push_back("");
        else
            result.back() += *i;
    }
    return result;
}
```

함수 `toUpper`와 `toWords`의 일반적인 반환값 위에 메시지 문자열을 얹도록 수정하려 한다.

![반환값에 부가 정보를 얹는 모습](../images/04/piggyback.jpg)

이 함수들의 반환값을 “장식(embellish)”할 것이다. 첫 번째 성분이 임의의 타입 `A`에 속하는 값이고 두 번째 성분이 문자열인 쌍을 캡슐화하는 템플릿 `Writer`를 정의하여 일반적인 방식으로 수행하자.

```cpp
template<typename A>
using Writer = pair<A, string>;
```

장식된 함수들은 다음과 같다.

```cpp
Writer<string> toUpper(string s) {
    string result;
    int (*toupperp)(int) = &toupper;
    transform(begin(s), end(s), back_inserter(result), toupperp);
    return make_pair(result, "toUpper ");
}

Writer<vector<string>> toWords(string s) {
    return make_pair(words(s), "toWords ");
}
```

이 두 함수를 합성하여 문자열을 대문자로 바꾸고 단어로 분할하며, 그 작업들의 로그도 생성하는 또 다른 장식된 함수를 만들고 싶다. 다음과 같이 할 수 있다.

```cpp
Writer<vector<string>> process(string s) {
    auto p1 = toUpper(s);
    auto p2 = toWords(p1.first);
    return make_pair(p2.first, p1.second + p2.second);
}
```

목표를 달성했다. 로그를 모으는 일은 더 이상 개별 함수의 관심사가 아니다. 각 함수는 자신의 메시지를 생성하고, 그 메시지들은 외부에서 더 큰 로그로 연결된다.

이제 전체 프로그램이 이런 방식으로 작성되었다고 상상해 보라. 반복적이고 오류가 발생하기 쉬운 코드라는 악몽이 펼쳐진다. 하지만 우리는 프로그래머다. 반복되는 코드를 다루는 방법을 알고 있다. 추상화하는 것이다! 다만 이것은 흔히 하는 추상화가 아니다. **함수 합성(function composition)** 자체를 추상화해야 한다. 그런데 합성은 범주론의 본질이다. 따라서 코드를 더 작성하기에 앞서 범주론적 관점에서 문제를 분석하자.

## Writer 범주

여러 함수의 반환 타입을 장식하여 몇몇 부가 기능을 덧붙인다는 발상은 매우 유익한 것으로 드러난다. 이런 예를 더 많이 보게 될 것이다. 출발점은 우리의 일반적인 타입과 함수의 범주다. 타입은 대상으로 그대로 두되 사상을 장식된 함수로 재정의할 것이다.

예를 들어 `int`에서 `bool`로 가는 함수 `isEven`을 장식하고자 한다고 가정하자. 그것을 장식된 함수로 표현되는 사상으로 바꾼다. 중요한 점은 장식된 함수가 쌍을 반환하더라도 이 사상을 여전히 대상 `int`와 `bool` 사이의 화살표로 간주한다는 것이다.

```cpp
pair<bool, string> isEven(int n) {
    return make_pair(n % 2 == 0, "isEven ");
}
```

범주의 법칙에 따르면 이 사상을 대상 `bool`에서 다른 어떤 대상으로 가는 사상과 합성할 수 있어야 한다. 특히 앞에서 만든 `negate`와 합성할 수 있어야 한다.

```cpp
pair<bool, string> negate(bool b) {
    return make_pair(!b, "Not so! ");
}
```

명백히 입력과 출력이 일치하지 않으므로 일반적인 함수를 합성하는 방식과 동일하게 이 두 사상을 합성할 수는 없다. 그 합성은 다음과 같은 형태여야 한다.

```cpp
pair<bool, string> isOdd(int n) {
    pair<bool, string> p1 = isEven(n);
    pair<bool, string> p2 = negate(p1.first);
    return make_pair(p2.first, p1.second + p2.second);
}
```

우리가 구성 중인 이 새로운 범주에서 두 사상을 합성하기 위한 방법은 다음과 같다.

1. 첫 번째 사상에 대응하는 장식된 함수를 실행한다.
2. 결과 쌍의 첫 번째 성분을 꺼내 두 번째 사상에 대응하는 장식된 함수에 전달한다.
3. 첫 번째 결과의 두 번째 성분(문자열)과 두 번째 결과의 두 번째 성분(문자열)을 연결한다.
4. 최종 결과의 첫 번째 성분과 연결된 문자열을 결합하여 새로운 쌍을 반환한다.

C++에서 이 합성을 고차 함수로 추상화하려면 범주의 세 대상에 대응하는 세 타입을 매개변수로 하는 템플릿을 사용해야 한다. 우리의 규칙에 따라 합성 가능한 장식된 두 함수를 받아서 세 번째 장식된 함수를 반환해야 한다.

```cpp
template<typename A, typename B, typename C>
function<Writer<C>(A)> compose(function<Writer<B>(A)> m1,
                               function<Writer<C>(B)> m2)
{
    return [m1, m2](A x) {
        auto p1 = m1(x);
        auto p2 = m2(p1.first);
        return make_pair(p2.first, p1.second + p2.second);
    };
}
```

이제 앞의 예로 돌아가 새로운 템플릿을 이용하여 `toUpper`와 `toWords`의 합성을 구현할 수 있다.

```cpp
Writer<vector<string>> process(string s) {
    return compose<string, string, vector<string>>(
        toUpper, toWords)(s);
}
```

`compose` 템플릿에 타입을 전달하는 잡음이 여전히 많다. 반환 타입 추론을 지원하는 일반화된 람다 함수를 제공하는 C++14 준수 컴파일러가 있다면 이를 피할 수 있다(이 코드는 Eric Niebler의 공로다).

```cpp
auto const compose = [](auto m1, auto m2) {
    return [m1, m2](auto x) {
        auto p1 = m1(x);
        auto p2 = m2(p1.first);
        return make_pair(p2.first, p1.second + p2.second);
    };
};
```

이 새로운 정의에서는 `process`의 구현이 다음처럼 단순해진다.

```cpp
Writer<vector<string>> process(string s) {
    return compose(toUpper, toWords)(s);
}
```

하지만 아직 끝나지 않았다. 새 범주에서 합성을 정의했지만 항등 사상은 무엇인가? 일반적인 항등 함수가 아니다! 그것들은 타입 A에서 다시 타입 A로 가는 사상이어야 하므로 다음 형태의 장식된 함수다.

```cpp
Writer<A> identity(A);
```

이 함수들은 합성에 대해 항등원으로 동작해야 한다. 합성의 정의를 살펴보면 항등 사상은 인수를 변경하지 않고 전달하며 로그에는 빈 문자열만 기여해야 한다는 사실을 알 수 있다.

```cpp
template<typename A>
Writer<A> identity(A x) {
    return make_pair(x, "");
}
```

방금 정의한 범주가 실제로 정당한 범주임을 쉽게 확인할 수 있다. 특히 우리의 합성은 자명하게 결합 법칙을 만족한다. 각 쌍의 첫 번째 성분에 일어나는 일을 따라가 보면 결합 법칙을 만족하는 일반적인 함수 합성일 뿐이다. 두 번째 성분들은 연결되는데, 문자열 연결 또한 결합 법칙을 만족한다.

예리한 독자는 이 구성을 문자열 모노이드뿐 아니라 임의의 모노이드로 일반화하기 쉽다는 사실을 알아차렸을 수도 있다. `compose` 안에서 `mappend`를, `identity` 안에서 `mempty`를 사용하면 된다(`+`와 `""` 대신). 로깅의 대상을 문자열로만 제한할 이유는 없다. 훌륭한 라이브러리 작성자는 라이브러리가 동작하도록 하는 최소한의 제약을 알아낼 수 있어야 한다. 여기서 로깅 라이브러리의 유일한 요구 사항은 로그가 모노이드 성질을 갖는다는 것이다.

## Haskell의 Writer

Haskell에서는 동일한 것이 조금 더 간결하고 컴파일러로부터 훨씬 더 많은 도움을 받을 수도 있다. `Writer` 타입을 정의하는 것부터 시작하자.

```haskell
type Writer a = (a, String)
```

여기에서는 C++의 `typedef`(또는 `using`)와 동등한 타입 별칭을 정의하고 있을 뿐이다. 타입 `Writer`는 타입 변수 `a`를 매개변수로 가지며 `a`와 `String`의 쌍과 동등하다. 쌍의 구문은 최소한이다. 쉼표로 구분된 두 항목을 괄호에 넣으면 된다.

우리의 사상들은 임의의 타입에서 어떤 `Writer` 타입으로 가는 함수다.

```haskell
a -> Writer b
```

합성을 재미있는 중위 연산자로 선언할 것이다. 이 연산자는 때때로 “물고기(fish)”라고 불린다.

```haskell
(>=>) :: (a -> Writer b) -> (b -> Writer c) -> (a -> Writer c)
```

이것은 두 인수를 받는 함수인데, 두 인수는 그 자체가 함수이며 결과도 함수다. 첫 번째 인수의 타입은 `(a -> Writer b)`, 두 번째 인수의 타입은 `(b -> Writer c)`이고 결과의 타입은 `(a -> Writer c)`이다.

이 중위 연산자의 정의는 다음과 같다. 두 인수 `m1`과 `m2`가 물고기 모양 기호의 양옆에 나타난다.

```haskell
m1 >=> m2 = \x ->
    let (y, s1) = m1 x
        (z, s2) = m2 y
    in (z, s1 ++ s2)
```

결과는 하나의 인수 `x`를 받는 람다 함수다. 람다는 역슬래시로 적는다. 다리 하나가 잘린 그리스 문자 $\lambda$라고 생각하자.

`let` 표현식은 보조 변수를 선언할 수 있게 한다. 여기서는 `m1` 호출의 결과를 변수 쌍 `(y, s1)`과 패턴 매칭하고, 첫 번째 패턴에서 얻은 인수 `y`로 `m2`를 호출한 결과를 `(z, s2)`와 매칭한다.

Haskell에서는 C++에서 했듯이 접근자(accessor)를 사용하기보다 쌍을 패턴 매칭하는 것이 일반적이다. 그 외의 부분에서는 두 구현이 매우 직접적으로 대응한다.

`let` 표현식의 전체 값은 `in` 절에서 지정한다. 여기서는 첫 번째 성분이 `z`이고 두 번째 성분이 두 문자열을 연결한 `s1++s2`인 쌍이다.

우리 범주의 항등 사상도 정의하겠다. 하지만 훨씬 뒤에 분명해질 이유로 그 이름을 `return`이라고 하겠다.

```haskell
return :: a -> Writer a
return x = (x, "")
```

완전성을 위해 장식된 함수 `upCase`와 `toWords`의 Haskell 버전도 작성해 보자.

```haskell
upCase :: String -> Writer String
upCase s = (map toUpper s, "upCase ")

toWords :: String -> Writer [String]
toWords s = (words s, "toWords ")
```

함수 `map`은 C++의 `transform`에 대응한다. 문자 함수 `toUpper`를 문자열 `s`에 적용한다. 보조 함수 `words`는 표준 Prelude 라이브러리에 정의되어 있다.

마지막으로 물고기 연산자의 도움을 받아 두 함수를 합성한다.

```haskell
process :: String -> Writer [String]
process = upCase >=> toWords
```

## 클라이슬리 범주

내가 이 범주를 즉석에서 발명한 것이 아님을 짐작했을 수도 있다. 이것은 소위 클라이슬리 범주(Kleisli category)의 예로, 모나드(monad)에 기반한 범주다. 아직 모나드를 논의할 준비가 되지는 않았지만 모나드가 무엇을 할 수 있는지 맛보게 하고 싶었다. 우리의 제한된 목적에서 클라이슬리 범주의 대상은 기반 프로그래밍 언어의 타입들이다. 타입 $A$에서 타입 $B$로 가는 사상은 $A$에서 특정 장식을 이용해 $B$로부터 유도된 타입으로 가는 함수다. 각각의 클라이슬리 범주는 그러한 사상들을 합성하는 고유한 방식과 그 합성에 대한 항등 사상들을 정의한다. (나중에는 부정확한 용어인 “장식”이 범주에서의 자기 함자(endofunctor) 개념에 대응한다는 사실을 볼 것이다.)

이 장에서 범주의 기반으로 사용한 특정한 모나드는 **Writer 모나드(writer monad)**라고 부르며 함수 실행의 로그를 기록하거나 추적하는 데 쓰인다. 또한 순수 계산에 효과를 포함시키는 더 일반적인 메커니즘의 예이기도 하다. 이전에 프로그래밍 언어의 타입과 함수를 집합의 범주에서 모델링할 수 있다는 것을 살펴보았다(평소처럼 바닥값을 무시하면서). 여기서는 이 모델을 조금 다른 범주로 확장했다. 사상들이 장식된 함수들로 표현되며, 합성이 한 함수의 출력을 다른 함수의 입력에 전달하는 것 이상의 일을 하는 범주다. 우리가 활용할 수 있는 자유도가 하나 더 생겼다. 합성 자체다. 명령형 언어에서 전통적으로 부수 효과를 이용해 구현하는 프로그램에 단순한 지시적 의미론을 부여할 수 있게 하는 것이 바로 이 자유도임이 밝혀진다.

## 연습 문제

인수의 모든 가능한 값에 대해 정의되지 않는 함수를 부분 함수라고 한다. 수학적 의미에서 진정한 함수는 아니므로 표준적인 범주론의 틀에 맞지 않는다. 하지만 장식된 타입 `optional`을 반환하는 함수로 표현할 수는 있다.

```cpp
template<typename A>
class optional {
    bool _isValid;
    A _value;
public:
    optional()    : _isValid(false) {}
    optional(A v) : _isValid(true), _value(v) {}
    bool isValid() const { return _isValid; }
    A value() const { return _value; }
};
```

예를 들어 장식된 함수 `safe_root`의 구현은 다음과 같다.

```cpp
optional<double> safe_root(double x) {
    if (x >= 0) return optional<double>{sqrt(x)};
    else return optional<double>{};
}
```

연습 문제는 다음과 같다.

1. 부분 함수에 대한 클라이슬리 범주를 구성하라(합성과 항등 사상을 정의하라).
2. 인수가 0과 다를 때 유효한 역수를 반환하는 장식된 함수 `safe_reciprocal`을 구현하라.
3. 가능할 때마다 `sqrt(1/x)`를 계산하는 `safe_root_reciprocal`을 구현하기 위해 함수 `safe_root`와 `safe_reciprocal`을 합성하라.

> **역주 (기술적 참고):** C++ 예제는 원문의 설명을 위한 구현이다. 현대 C++17부터는 표준 라이브러리의 `std::optional`을 사용할 수 있다. `<cctype>`의 문자 분류·변환 함수에 전달하는 값은 `unsigned char`로 표현 가능한 값 또는 EOF여야 한다. Haskell 예제에서는 `toUpper`를 `Data.Char`에서 가져오고, Prelude의 `return`과 이름이 겹치지 않도록 처리해야 한다.

---

원저자: Bartosz Milewski. 영어 원문: [Kleisli Categories](https://github.com/hmemcpy/milewski-ctfp-pdf/blob/01d9453871c59e08130136f936aaa0ca10de71cb/src/content/1.4/kleisli-categories.tex). 비공식 한국어 번역 초안 · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).

[이전 장: 3. 크고 작은 범주](03-categories-great-and-small.html)

[다음 장: 5. 곱과 쌍대곱](05-products-and-coproducts.html)
